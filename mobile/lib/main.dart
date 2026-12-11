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

class _ChatPageState extends State<ChatPage> {
  static const apiBaseUrl = String.fromEnvironment(
    'EDITEK_AI_API_URL',
    defaultValue: 'https://calculator-gemini-proxy.vercel.app/api/editek',
  );

  final controller = TextEditingController();
  final scrollController = ScrollController();
  final imagePicker = ImagePicker();
  final messages = <Map<String, String>>[];
  final attachments = <PlatformFile>[];
  bool sending = false;

  Future<void> pickAttachments() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.any,
      );
      if (result == null || result.files.isEmpty || !mounted) return;
      setState(() => attachments.addAll(result.files));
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
          PlatformFile(name: photo.name, path: photo.path, size: size),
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
      final uri = Uri.parse(apiBaseUrl);
      final result = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'prompt': text}),
      ).timeout(const Duration(seconds: 65));

      final data = jsonDecode(result.body) as Map<String, dynamic>;
      if (result.statusCode != 200) {
        final message = data['error'] as String? ?? 'AI server returned ${result.statusCode}.';
        throw Exception(message);
      }
      final reply = data['summary'] as String?
          ?? data['reply'] as String?
          ?? '';
      final imageBase64 = data['imageBase64'] as String?;
      setState(() => messages.add({
        'role': 'assistant',
        'content': reply,
        if (imageBase64 != null) 'imageBase64': imageBase64,
        if (data['mimeType'] is String) 'mimeType': data['mimeType'] as String,
      }));
    } catch (error) {
      if (mounted) {
        final rawMessage = error.toString();
        final message = rawMessage.startsWith('Exception: ')
            ? rawMessage.substring('Exception: '.length)
            : 'I could not connect to EDITEK AI. Please check your internet connection and try again.';
        setState(() => messages.add({
          'role': 'assistant',
          'content': message,
        }));
      }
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
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if ((message['content'] ?? '').isNotEmpty)
                                  Text(message['content']!),
                                if (message['imageBase64'] != null) ...[
                                  if ((message['content'] ?? '').isNotEmpty)
                                    const SizedBox(height: 8),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Image.memory(
                                      base64Decode(message['imageBase64']!),
                                      fit: BoxFit.contain,
                                      width: 280,
                                      errorBuilder: (context, error, stack) =>
                                          const Text('The generated image could not be displayed.'),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),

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
                          'Selected on this device. Sending files to the AI will be enabled in a later update.',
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
