import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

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

class ChatAttachment {
  const ChatAttachment({required this.name, required this.path, required this.size});
  final String name;
  final String? path;
  final int size;
}

class _ChatPageState extends State<ChatPage> {
  // EDITEK AI talks directly to the dedicated Vercel Gemini function.
  static final Uri apiUri = Uri.parse(
    'https://calculator-gemini-proxy.vercel.app/api/editek',
  );

  final controller = TextEditingController();
  final scrollController = ScrollController();
  final imagePicker = ImagePicker();
  final messages = <Map<String, String>>[];
  final attachments = <ChatAttachment>[];
  bool sending = false;

  Future<void> pickAttachments() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.any,
      );
      if (result == null || result.files.isEmpty || !mounted) return;
      setState(() => attachments.addAll(result.files.map((file) => ChatAttachment(
            name: file.name,
            path: file.path,
            size: file.size,
          ))));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open files: $error')),
        );
      }
    }
  }

  Future<void> scanWithCamera() async {
    try {
      final photo = await imagePicker.pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
        maxWidth: 2048,
        maxHeight: 2048,
      );
      if (photo == null || !mounted) return;
      final size = await photo.length();
      setState(() {
        attachments.add(
          ChatAttachment(name: photo.name, path: photo.path, size: size),
        );
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not open camera: $error')),
        );
      }
    }
  }

  void removeAttachment(int index) {
    setState(() => attachments.removeAt(index));
  }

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
      // The Vercel EDITEK endpoint accepts a single prompt. Include the
      // conversation so follow-up questions retain their context.
      final prompt = messages.map((message) {
        final role = message['role'] == 'assistant' ? 'EDITEK AI' : 'User';
        return '$role: ${message['content'] ?? ''}';
      }).join('\n\n');

      final result = await http.post(
        apiUri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'prompt': prompt}),
      ).timeout(const Duration(seconds: 55));

      if (result.statusCode != 200) {
        String detail = 'AI server returned ${result.statusCode}.';
        try {
          final errorData = jsonDecode(result.body) as Map<String, dynamic>;
          if (errorData['error'] is String) detail = errorData['error'] as String;
        } catch (_) {}
        throw Exception(detail);
      }

      final data = jsonDecode(result.body) as Map<String, dynamic>;
      final reply = data['summary'] as String? ??
          data['reply'] as String? ??
          'I could not produce a reply.';
      setState(() => messages.add({'role': 'assistant', 'content': reply}));
    } catch (error) {
      setState(() => messages.add({
            'role': 'assistant',
            'content': 'Connection notice: $error',
          }));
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
                padding: const EdgeInsets.fromLTRB(8, 8, 12, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (attachments.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.only(left: 4, bottom: 4),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (var i = 0; i < attachments.length; i++)
                              InputChip(
                                avatar: const Icon(Icons.attach_file, size: 16),
                                label: SizedBox(
                                  width: 110,
                                  child: Text(
                                    attachments[i].name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                onDeleted: () => removeAttachment(i),
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.only(left: 6, bottom: 6),
                        child: Text(
                          'Attachments can be selected here; sending them to AI is coming in a later update.',
                          style: TextStyle(fontSize: 10, color: Colors.grey),
                        ),
                      ),
                    ],
                    Row(
                      children: [
                        IconButton(
                          onPressed: sending ? null : pickAttachments,
                          icon: const Icon(Icons.add_circle_outline),
                          tooltip: 'Add attachments',
                        ),
                        IconButton(
                          onPressed: sending ? null : scanWithCamera,
                          icon: const Icon(Icons.camera_alt_outlined),
                          tooltip: 'Scan with camera',
                        ),
                        const SizedBox(width: 2),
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
                              contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                  ],
                ),
              ),
            ),
          ],
        ),
      );
}
