import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

void main() => runApp(const EditekAiApp());

class EditekAiApp extends StatelessWidget {
  const EditekAiApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'EDITEK AI',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF2457C5)),
          useMaterial3: true,
        ),
        home: const ChatPage(),
      );
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  static const apiBaseUrl = String.fromEnvironment(
    'EDITEK_AI_API_URL',
    defaultValue: 'https://YOUR-EDITEK-AI-SERVER.example.com',
  );

  final controller = TextEditingController();
  final scrollController = ScrollController();
  final messages = <Map<String, String>>[];
  bool sending = false;

  Future<void> sendMessage() async {
    final text = controller.text.trim();
    if (text.isEmpty || sending) return;
    setState(() {
      messages.add({'role': 'user', 'content': text});
      sending = true;
      controller.clear();
    });
    scrollToBottom();

    try {
      final uri = Uri.parse('$apiBaseUrl/v1/chat');
      if (uri.host == 'YOUR-EDITEK-AI-SERVER.example.com') {
        throw Exception('The AI server has not been configured yet.');
      }
      final result = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'messages': messages}),
      ).timeout(const Duration(seconds: 60));

      if (result.statusCode != 200) {
        throw Exception('AI server returned ${result.statusCode}.');
      }
      final data = jsonDecode(result.body) as Map<String, dynamic>;
      final reply = data['reply'] as String? ?? 'I could not produce a reply.';
      setState(() => messages.add({'role': 'assistant', 'content': reply}));
    } catch (error) {
      setState(() => messages.add({'role': 'assistant', 'content': 'Connection notice: $error'}));
    } finally {
      if (mounted) {
        setState(() => sending = false);
        scrollToBottom();
      }
    }
  }

  void scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollController.hasClients) {
        scrollController.animateTo(
          scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    controller.dispose();
    scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('EDITEK AI', style: TextStyle(fontWeight: FontWeight.bold)),
              Text('EDITEK SOLUTIONS', style: TextStyle(fontSize: 11, letterSpacing: 1.2)),
            ],
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: messages.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.auto_awesome, size: 54),
                            SizedBox(height: 16),
                            Text('Welcome to EDITEK AI', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold)),
                            SizedBox(height: 8),
                            Text('Your AI assistant. Ask a question to get started.', textAlign: TextAlign.center),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      controller: scrollController,
                      padding: const EdgeInsets.all(16),
                      itemCount: messages.length,
                      itemBuilder: (context, index) {
                        final message = messages[index];
                        final isUser = message['role'] == 'user';
                        return Align(
                          alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                          child: Container(
                            constraints: const BoxConstraints(maxWidth: 320),
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: isUser
                                  ? Theme.of(context).colorScheme.primaryContainer
                                  : Theme.of(context).colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text(message['content'] ?? ''),
                          ),
                        );
                      },
                    ),
            ),
            if (sending) const LinearProgressIndicator(minHeight: 2),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        minLines: 1,
                        maxLines: 5,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => sendMessage(),
                        decoration: const InputDecoration(
                          hintText: 'Ask EDITEK AI...',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: sending ? null : sendMessage,
                      icon: const Icon(Icons.send),
                      tooltip: 'Send message',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}
