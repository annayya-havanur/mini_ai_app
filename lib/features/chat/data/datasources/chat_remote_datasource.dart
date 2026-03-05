import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../../../../core/errors/exceptions.dart';
import '../../../../core/utils/rate_limiter.dart';
import '../../domain/entities/message_entity.dart';
import 'message_model.dart';

abstract class ChatRemoteDataSource {
  Future<List<MessageModel>> getMessages(String conversationId);
  Future<MessageModel> sendMessage(
      String conversationId, String content, String userId);
  Future<MessageModel> retryMessage(
      String conversationId, String messageId, String userId);
  Stream<List<MessageModel>> watchMessages(String conversationId);
}

class ChatRemoteDataSourceImpl implements ChatRemoteDataSource {
  final FirebaseFirestore firestore;
  final RateLimiter rateLimiter;
  final _uuid = const Uuid();

  // Sentinel values that mean "no real key configured"
  static const _placeholders = {
    '',
    'your_openai_api_key_here',
    'sk-xxxxxxxx',
    'YOUR_KEY',
  };

  ChatRemoteDataSourceImpl({
    required this.firestore,
    required this.rateLimiter,
  });

  // ── Firestore helpers ────────────────────────────────────────────────────

  CollectionReference _msgs(String cid) => firestore
      .collection('conversations')
      .doc(cid)
      .collection('messages');

  // ── Public API ───────────────────────────────────────────────────────────

  @override
  Future<List<MessageModel>> getMessages(String conversationId) async {
    try {
      final snap = await _msgs(conversationId)
          .orderBy('createdAt', descending: false)
          .get();
      return snap.docs
          .map((d) => MessageModel.fromFirestore(d, conversationId))
          .toList();
    } catch (e) {
      throw ServerException('Failed to load messages: $e');
    }
  }

  @override
  Stream<List<MessageModel>> watchMessages(String conversationId) {
    return _msgs(conversationId)
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snap) => snap.docs
            .map((d) => MessageModel.fromFirestore(d, conversationId))
            .toList());
  }

  @override
  Future<MessageModel> sendMessage(
      String conversationId, String content, String userId) async {
    if (!rateLimiter.isAllowed(userId)) throw const RateLimitException();

    final userMsgId = _uuid.v4();
    final aiMsgId = _uuid.v4();
    final now = DateTime.now();

    try {
      // ── 1. Persist user message immediately ──────────────────────────
      final userMsg = MessageModel(
        id: userMsgId,
        conversationId: conversationId,
        content: content,
        role: MessageRole.user,
        status: MessageStatus.sent,
        createdAt: now,
      );
      await _msgs(conversationId).doc(userMsgId).set(userMsg.toJson());

      // ── 2. Persist AI streaming placeholder ──────────────────────────
      final placeholder = MessageModel(
        id: aiMsgId,
        conversationId: conversationId,
        content: '',
        role: MessageRole.assistant,
        status: MessageStatus.streaming,
        // +50 ms so it sorts after the user message
        createdAt: now.add(const Duration(milliseconds: 50)),
      );
      await _msgs(conversationId).doc(aiMsgId).set(placeholder.toJson());

      // ── 3. Update conversation list metadata ─────────────────────────
      await firestore.collection('conversations').doc(conversationId).update({
        'lastMessage': content.length > 60
            ? '${content.substring(0, 60)}...'
            : content,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      // ── 4. Fire-and-forget AI fetch; Firestore stream delivers updates
      unawaited(_fetchAndStream(
        conversationId: conversationId,
        aiMsgId: aiMsgId,
        userMessage: content,
      ));

      return userMsg;
    } on RateLimitException {
      rethrow;
    } catch (e) {
      throw ServerException('Failed to send message: $e');
    }
  }

  @override
  Future<MessageModel> retryMessage(
      String conversationId, String messageId, String userId) async {
    try {
      final doc = await _msgs(conversationId).doc(messageId).get();
      if (!doc.exists) throw ServerException('Message not found');
      final msg = MessageModel.fromFirestore(doc, conversationId);
      // Delete the failed message then resend
      await _msgs(conversationId).doc(messageId).delete();
      return sendMessage(conversationId, msg.content, userId);
    } catch (e) {
      throw ServerException('Failed to retry: $e');
    }
  }

  // ── AI dispatcher ─────────────────────────────────────────────────────────

  Future<void> _fetchAndStream({
    required String conversationId,
    required String aiMsgId,
    required String userMessage,
  }) async {
    try {
      // Read key at call-time so hot-reload picks up changes
      final raw = dotenv.maybeGet('OPENAI_API_KEY')?.trim() ?? '';
      final isRealKey = raw.isNotEmpty && !_placeholders.contains(raw);

      if (isRealKey) {
        await _openAiStream(
          conversationId: conversationId,
          aiMsgId: aiMsgId,
          userMessage: userMessage,
          apiKey: raw,
        );
      } else {
        await _localSimulation(
          conversationId: conversationId,
          aiMsgId: aiMsgId,
          userMessage: userMessage,
        );
      }
    } catch (e) {
      // Always surface errors — never leave the message stuck in "streaming"
      try {
        await _msgs(conversationId).doc(aiMsgId).update({
          'content':
              '⚠️ Error generating response: ${_sanitiseError(e)}\n\nTap the retry icon to try again.',
          'status': MessageStatus.error.name,
        });
      } catch (_) {}
    }
  }

  String _sanitiseError(Object e) {
    final s = e.toString();
    // Strip internal class names; keep the human-readable part
    if (s.contains('ServerException:')) {
      return s.replaceAll('ServerException: ', '');
    }
    return s.length > 200 ? '${s.substring(0, 200)}…' : s;
  }

  // ── OpenAI SSE streaming ──────────────────────────────────────────────────

  Future<void> _openAiStream({
    required String conversationId,
    required String aiMsgId,
    required String userMessage,
    required String apiKey,
  }) async {
    final request = http.Request(
      'POST',
      Uri.parse('https://api.openai.com/v1/chat/completions'),
    )
      ..headers.addAll({
        'Authorization': 'Bearer $apiKey',
        'Content-Type': 'application/json',
        'Accept': 'text/event-stream',
      })
      ..body = jsonEncode({
        'model': 'gpt-4o-mini',
        'stream': true,
        'max_tokens': 1024,
        'temperature': 0.7,
        'messages': [
          {
            'role': 'system',
            'content': 'You are a helpful, concise AI assistant inside a '
                'mobile chat app called Mini AI Chat. Give clear, '
                'well-structured answers. Use bullet points and code blocks '
                'where they improve clarity. Keep responses focused.',
          },
          {'role': 'user', 'content': userMessage},
        ],
      });

    final client = http.Client();
    try {
      final response = await client.send(request).timeout(
            const Duration(seconds: 30),
            onTimeout: () =>
                throw ServerException('OpenAI request timed out after 30 s'),
          );

      if (response.statusCode != 200) {
        final body = await response.stream.bytesToString();
        String msg;
        try {
          final json = jsonDecode(body) as Map<String, dynamic>;
          msg = (json['error'] as Map?)?['message'] as String? ?? body;
        } catch (_) {
          msg = body;
        }
        throw ServerException('OpenAI ${response.statusCode}: $msg');
      }

      final buf = StringBuffer();
      var lastWrite = DateTime.now();

      await for (final line in response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
        if (!line.startsWith('data: ')) continue;
        final payload = line.substring(6).trim();
        if (payload == '[DONE]') break;

        try {
          final json = jsonDecode(payload) as Map<String, dynamic>;
          final choices = json['choices'] as List?;
          if (choices == null || choices.isEmpty) continue;
          final delta = choices.first['delta'] as Map<String, dynamic>?;
          final token = delta?['content'] as String?;
          if (token == null || token.isEmpty) continue;

          buf.write(token);

          // Throttle: write to Firestore at most every 120 ms
          final now = DateTime.now();
          if (now.difference(lastWrite).inMilliseconds >= 120) {
            lastWrite = now;
            await _msgs(conversationId).doc(aiMsgId).update({
              'content': buf.toString(),
              'status': MessageStatus.streaming.name,
            });
          }
        } catch (_) {
          // Malformed SSE chunk — skip silently
        }
      }

      // Final write — mark complete
      final finalContent = buf.toString().trim();
      await _msgs(conversationId).doc(aiMsgId).update({
        'content': finalContent.isEmpty
            ? "I couldn't generate a response. Please try again."
            : finalContent,
        'status': MessageStatus.done.name,
      });
    } finally {
      client.close();
    }
  }

  // ── Local simulation fallback (no API key needed) ─────────────────────────

  Future<void> _localSimulation({
    required String conversationId,
    required String aiMsgId,
    required String userMessage,
  }) async {
    final response = _buildLocalResponse(userMessage);
    final words = response.split(' ');
    final buf = StringBuffer();

    for (var i = 0; i < words.length; i++) {
      await Future.delayed(
          Duration(milliseconds: 30 + Random().nextInt(50)));
      buf.write(i == 0 ? words[i] : ' ${words[i]}');

      // Write every 4 words to keep UI feeling responsive
      if (i % 4 == 3 || i == words.length - 1) {
        await _msgs(conversationId).doc(aiMsgId).update({
          'content': buf.toString(),
          'status': MessageStatus.streaming.name,
        });
      }
    }

    await _msgs(conversationId).doc(aiMsgId).update({
      'content': buf.toString(),
      'status': MessageStatus.done.name,
    });
  }

  String _buildLocalResponse(String input) {
    final q = input.toLowerCase().trim();

    if (RegExp(r'\b(hi|hello|hey|howdy)\b').hasMatch(q)) {
      return "Hello! 👋 I'm your AI assistant. I can help with coding, writing, math, brainstorming, and more. What's on your mind?";
    }
    if (q.contains('how are you')) {
      return "I'm running perfectly and ready to help! I don't experience feelings, but I'm fully operational. What can I do for you today?";
    }
    if (q.contains('who are you') || q.contains('what are you')) {
      return "I'm Mini AI Chat — an AI assistant built with Flutter and Firebase. I'm here to help with questions, tasks, and conversations. How can I assist you?";
    }
    if (q.contains('flutter') || q.contains('dart')) {
      return "Flutter is Google's cross-platform UI toolkit for building iOS, Android, Web, and Desktop apps from a single Dart codebase.\n\nKey highlights:\n• Everything is a widget — composable and reactive\n• BLoC / Riverpod / Provider for state management\n• Hot reload for instant feedback\n• Native performance via Skia / Impeller\n\nWhat specific Flutter topic would you like to explore?";
    }
    if (q.contains('code') || q.contains('bug') || q.contains('error') ||
        q.contains('function') || q.contains('debug')) {
      return "I'd love to help with your code! Please share:\n\n1. The code snippet or error message\n2. What you expected to happen\n3. What actually happened\n\nFeel free to paste your code and I'll walk through it with you.";
    }
    if (q.contains('math') || q.contains('calculat') ||
        q.contains('equation')) {
      return "Happy to help with math! Please share the problem or equation. I can handle arithmetic, algebra, calculus, statistics, and more.";
    }
    if (q.contains('thank')) {
      return "You're very welcome! 😊 Feel free to come back any time you have more questions.";
    }
    if (q.contains('weather')) {
      return "I don't have access to real-time data, but I can recommend:\n\n• Weather.com — detailed hourly forecasts\n• AccuWeather — local radar and alerts\n• Your phone's built-in Weather app\n\nIs there anything else I can help with?";
    }
    if (q.startsWith('what is') || q.startsWith('explain') ||
        q.startsWith('how does') || q.startsWith('define')) {
      final topic = input
          .replaceAll(
              RegExp(r'^(what is|explain|how does|define)\s*',
                  caseSensitive: false),
              '')
          .trim();
      return "Great question about \"$topic\"!\n\nThis topic has several interesting dimensions. To give you the most accurate and useful answer, could you share a bit more context about what aspect you'd like to focus on? For example:\n\n• Are you looking for a beginner-friendly overview?\n• Do you want to understand how it works technically?\n• Are you trying to apply it to a specific problem?\n\nWith that context, I can tailor my response to be most helpful.";
    }
    if (q.contains('help') || q.contains('what can you do')) {
      return "Here's what I can help with:\n\n• 💻 Coding — debugging, code review, explanations\n• ✍️ Writing — drafting, editing, summarising\n• 🧠 Learning — explaining concepts clearly\n• 🔢 Math — problem solving and calculations\n• 💡 Brainstorming — ideas, plans, outlines\n• 🌐 General Q&A — answering your questions\n\nJust type your question and I'll do my best!";
    }

    final fallbacks = [
      "That's an interesting question! To give you the most helpful answer, could you share a bit more context? The more detail you provide, the better I can tailor my response.",
      "Good question! I want to make sure I understand what you're asking before diving in. Could you elaborate a little? For example, what's the context or goal behind your question?",
      "I'd love to help with that. To give you the best answer possible, a little more context would go a long way — what are you trying to achieve, and what have you tried so far?",
    ];
    return fallbacks[Random().nextInt(fallbacks.length)];
  }
}

// Suppress 'unawaited future' lint for intentional fire-and-forget
void unawaited(Future<void> future) {}
