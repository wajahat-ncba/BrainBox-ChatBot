import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:convert';
import 'dart:io';

import '../loginscreen/login_screen.dart';
import '../services/chat_services.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ChatService _chatService = ChatService();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final ImagePicker _picker = ImagePicker();

  List<Map<String, dynamic>> _messages = [];
  List<Map<String, dynamic>> _chatHistory = [];
  bool _isLoading = false;
  bool _isSending = false;
  String? _currentChatId;
  File? _selectedImage;

  @override
  void initState() {
    super.initState();
    _initializeChat();
    _loadChatHistory();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _initializeChat() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null) {
      try {
        _currentChatId = await _chatService.createNewChat(currentUser.uid, 'BrainBox Chat');
        print('Chat initialized with ID: $_currentChatId');
      } catch (e) {
        print('Error initializing chat: $e');
        _showErrorSnackBar('Failed to initialize chat: $e');
      }
    }
  }

  Future<void> _loadChatHistory() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null) {
      try {
        final history = await _chatService.getUserChats(currentUser.uid);
        if (mounted) {
          setState(() {
            _chatHistory = history;
          });
        }
        print('Loaded ${history.length} chats');
      } catch (e) {
        print('Error loading chat history: $e');
      }
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1024,
        maxHeight: 1024,
      );

      if (image != null) {
        setState(() {
          _selectedImage = File(image.path);
        });
        print('Image selected: ${image.path}');
      }
    } catch (e) {
      print('Error picking image: $e');
      _showErrorSnackBar('Error picking image: $e');
    }
  }

  void _showImageSourceDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Color(0xff1b1e1f),
          title: Text('Select Image Source', style: TextStyle(color: Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: Icon(Icons.camera_alt, color: Colors.white),
                title: Text('Camera', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.camera);
                },
              ),
              ListTile(
                leading: Icon(Icons.photo_library, color: Colors.white),
                title: Text('Gallery', style: TextStyle(color: Colors.white)),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(ImageSource.gallery);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _createNewChat() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null) {
      try {
        setState(() {
          _messages.clear();
          _selectedImage = null;
        });
        _currentChatId = await _chatService.createNewChat(
            currentUser.uid,
            'New Chat ${DateTime.now().millisecondsSinceEpoch}'
        );
        await _loadChatHistory();
        Navigator.pop(context); // Close drawer
        _showSuccessSnackBar('New chat created!');
        print('New chat created with ID: $_currentChatId');
      } catch (e) {
        print('Error creating new chat: $e');
        _showErrorSnackBar('Failed to create new chat: $e');
      }
    }
  }

  Future<void> _deleteAllChats() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Color(0xff1b1e1f),
          title: Text('Delete All Chats', style: TextStyle(color: Colors.white)),
          content: Text(
            'Are you sure you want to delete all chat history? This action cannot be undone.',
            style: TextStyle(color: Colors.grey),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context); // Close dialog first
                try {
                  await _chatService.clearAllChats();
                  setState(() {
                    _messages.clear();
                    _chatHistory.clear();
                    _selectedImage = null;
                    _currentChatId = null;
                  });
                  Navigator.pop(context); // Close drawer
                  await _initializeChat(); // Create new chat
                  _showSuccessSnackBar('All chats deleted successfully!');
                } catch (e) {
                  print('Error deleting chats: $e');
                  _showErrorSnackBar('Failed to delete chats: $e');
                }
              },
              child: Text('Delete', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  Future<void> _logout() async {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: Color(0xff1b1e1f),
          title: Text('Logout', style: TextStyle(color: Colors.white)),
          content: Text(
            'Are you sure you want to logout?',
            style: TextStyle(color: Colors.grey),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: TextStyle(color: Colors.grey)),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(context); // Close dialog
                try {
                  await FirebaseAuth.instance.signOut();
                  if (mounted) {
                    Navigator.pushAndRemoveUntil(
                      context,
                      MaterialPageRoute(builder: (context) => LoginScreen()),
                          (route) => false,
                    );
                  }
                } catch (e) {
                  print('Error logging out: $e');
                  _showErrorSnackBar('Failed to logout: $e');
                }
              },
              child: Text('Logout', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  void _showChatHistory() {
    Navigator.pop(context); // Close drawer first
    showModalBottomSheet(
      context: context,
      backgroundColor: Color(0xff000000),
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.7,
          padding: EdgeInsets.all(16),
          child: Column(
            children: [
              // Handle bar
              Container(
                width: 40,
                height: 4,
                margin: EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey[600],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Chat History',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: Colors.grey),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              SizedBox(height: 16),
              Expanded(
                child: _chatHistory.isEmpty
                    ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.chat_bubble_outline,
                          color: Colors.grey, size: 64),
                      SizedBox(height: 16),
                      Text(
                        'No chat history available',
                        style: TextStyle(color: Colors.grey, fontSize: 16),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Start a new conversation!',
                        style: TextStyle(color: Colors.grey[600], fontSize: 14),
                      ),
                    ],
                  ),
                )
                    : RefreshIndicator(
                  onRefresh: _loadChatHistory,
                  child: ListView.builder(
                    itemCount: _chatHistory.length,
                    itemBuilder: (context, index) {
                      final chat = _chatHistory[index];
                      return Container(
                        margin: EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: Color(0xff1b1e1f),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey[800]!, width: 0.5),
                        ),
                        child: ListTile(
                          leading: Container(
                            padding: EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.blue.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(Icons.chat, color: Colors.blue, size: 20),
                          ),
                          title: Text(
                            chat['title'] ?? 'Untitled Chat',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Created: ${_formatDate(chat['createdAt'])}',
                                style: TextStyle(color: Colors.grey[400], fontSize: 12),
                              ),
                              if (chat['messageCount'] != null)
                                Text(
                                  '${chat['messageCount']} messages',
                                  style: TextStyle(color: Colors.grey[500], fontSize: 11),
                                ),
                            ],
                          ),
                          trailing: Icon(Icons.arrow_forward_ios,
                              color: Colors.grey[600], size: 16),
                          onTap: () {
                            Navigator.pop(context);
                            _loadSpecificChat(chat['id']);
                          },
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatDate(String? dateString) {
    if (dateString == null) return 'Unknown';
    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return 'Unknown';
    }
  }

  Future<void> _loadSpecificChat(String chatId) async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    try {
      setState(() {
        _isLoading = true;
        _currentChatId = chatId;
      });

      final messages = await _chatService.getChatMessages(currentUser.uid, chatId);

      if (mounted) {
        setState(() {
          _messages = messages;
          _isLoading = false;
        });
        _scrollToBottom();
        _showSuccessSnackBar('Chat loaded successfully!');
      }
    } catch (e) {
      print('Error loading chat: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      _showErrorSnackBar('Failed to load chat: $e');
    }
  }

  Future<void> _sendMessage() async {
    final messageText = _messageController.text.trim();
    if (messageText.isEmpty && _selectedImage == null) return;
    if (_isSending) return;

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) {
      _showErrorSnackBar('Please log in to send messages');
      return;
    }

    // Check if API key is configured
    if (!_chatService.isApiKeyConfigured()) {
      _showErrorSnackBar('Claude API key not configured. Please contact administrator.');
      return;
    }

    if (_currentChatId == null) {
      await _initializeChat();
      if (_currentChatId == null) {
        _showErrorSnackBar('Failed to initialize chat');
        return;
      }
    }

    // Add user message to UI immediately
    final userMessage = {
      'content': messageText.isNotEmpty ? messageText : 'Please describe this image',
      'role': 'user',
      'timestamp': DateTime.now().toIso8601String(),
      'hasImage': _selectedImage != null,
      'imagePath': _selectedImage?.path,
    };

    setState(() {
      _isSending = true;
      _messages.add(userMessage);
    });

    final tempImage = _selectedImage;
    _messageController.clear();
    setState(() {
      _selectedImage = null;
    });

    _scrollToBottom();

    try {
      String aiResponse;

      print('Sending message with image: ${tempImage != null}');

      if (tempImage != null) {
        // Validate image file
        if (!_chatService.isValidImageFile(tempImage.path)) {
          throw Exception('Invalid image format. Please select PNG, JPEG, GIF, or WebP.');
        }

        aiResponse = await _chatService.sendMessageWithImage(
          message: messageText.isNotEmpty ? messageText : 'Please describe this image',
          imagePath: tempImage.path,
          chatId: _currentChatId!,
          userId: currentUser.uid,
        );
      } else {
        aiResponse = await _chatService.sendMessage(
          message: messageText,
          chatId: _currentChatId!,
          userId: currentUser.uid,
        );
      }

      print('AI Response received: ${aiResponse.substring(0, 50)}...');

      if (mounted) {
        setState(() {
          _messages.add({
            'content': aiResponse,
            'role': 'assistant',
            'timestamp': DateTime.now().toIso8601String(),
            'hasImage': false,
          });
        });
      }

      _scrollToBottom();
      await _loadChatHistory();
    } catch (e) {
      print('Error sending message: $e');

      // Remove the user message that failed to send
      if (mounted) {
        setState(() {
          if (_messages.isNotEmpty && _messages.last['role'] == 'user') {
            _messages.removeLast();
          }
          // Restore the image if it was selected
          if (tempImage != null) {
            _selectedImage = tempImage;
          }
        });
      }

      _showErrorSnackBar('Failed to send message: ${e.toString()}');
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _showErrorSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red,
          duration: const Duration(seconds: 4),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showSuccessSnackBar(String message) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.white,
          duration: const Duration(seconds: 2),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _buildDrawer() {
    final currentUser = FirebaseAuth.instance.currentUser;

    return Drawer(
      backgroundColor: Color(0xff000000),
      child: Column(
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              color: Color(0xff000000),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: Color(0xff232627),
                  child: Icon(Icons.person, size: 35, color: Colors.white),
                ),
                SizedBox(height: 10),
                Text(
                  currentUser?.displayName ?? _extractNameFromEmail(currentUser?.email ?? 'User'),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  currentUser?.email ?? 'No email',
                  style: TextStyle(
                    color: Colors.grey,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                _buildDrawerItem(
                  icon: Icons.add_comment,
                  title: 'New Chat',
                  onTap: _createNewChat,
                ),
                _buildDrawerItem(
                  icon: Icons.history,
                  title: 'Chat History',
                  onTap: _showChatHistory,
                ),
                _buildDrawerItem(
                  icon: Icons.delete_sweep,
                  title: 'Delete All Chats',
                  onTap: _deleteAllChats,
                  isDestructive: true,
                ),
                Divider(color: Colors.grey[800]),
                _buildDrawerItem(
                  icon: Icons.logout,
                  title: 'Logout',
                  onTap: _logout,
                  isDestructive: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _extractNameFromEmail(String email) {
    if (email.contains('@')) {
      String name = email.split('@')[0];
      return name[0].toUpperCase() + name.substring(1);
    }
    return 'User';
  }

  Widget _buildDrawerItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return ListTile(
      leading: Icon(
        icon,
        color: isDestructive ? Colors.white: Colors.white,
      ),
      title: Text(
        title,
        style: TextStyle(
          color: isDestructive ? Colors.white : Colors.white,
          fontSize: 16,
        ),
      ),
      onTap: onTap,
      hoverColor: Colors.grey[800],
    );
  }

  Widget _buildMessage(Map<String, dynamic> message) {
    final isUser = message['role'] == 'user';
    final content = message['content'] as String;
    final hasImage = message['hasImage'] == true;
    final imagePath = message['imagePath'] as String?;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: Row(
        mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Color(0xff1b1e1f),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.smart_toy, size: 18, color: Colors.white),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.75,
              ),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isUser ? Color(0xff232627) : Color(0xff1b1e1f),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hasImage && imagePath != null) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(
                        File(imagePath),
                        height: 200,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            height: 100,
                            width: double.infinity,
                            color: Colors.grey[700],
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.broken_image, color: Colors.grey),
                                SizedBox(height: 4),
                                Text('Image not found',
                                    style: TextStyle(color: Colors.grey, fontSize: 12)),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    if (content.isNotEmpty) SizedBox(height: 8),
                  ],
                  if (content.isNotEmpty)
                    Text(
                      content,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 8),
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Color(0xff1b1e1f),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(Icons.person, size: 18, color: Colors.grey),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWelcomeContent() {
    return Column(
      children: [
        SizedBox(height: 50),
        Center(child: Image.asset("assets/img/logo.png", width: 154, height: 184)),
        SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: Center(
                child: Text(
                  "Welcome to BrainBox",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 40,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 20),
        Center(
          child: Text(
            "Start Chatting with BrainBox now.",
            style: TextStyle(
              color: Colors.grey,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        SizedBox(height: 2),
        Center(
          child: Text(
            "You can ask me anything or share images.",
            style: TextStyle(
              color: Colors.grey,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        SizedBox(height: 100),
      ],
    );
  }

  Widget _buildChatArea() {
    if (_isLoading) {
      return Expanded(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: Colors.white),
              SizedBox(height: 16),
              Text('Loading chat...', style: TextStyle(color: Colors.grey)),
            ],
          ),
        ),
      );
    }

    return Expanded(
      child: ListView.builder(
        controller: _scrollController,
        itemCount: _messages.length,
        itemBuilder: (context, index) {
          return _buildMessage(_messages[index]);
        },
      ),
    );
  }

  Widget _buildMessageInput() {
    return Column(
      children: [
        if (_selectedImage != null)
          Container(
            margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            padding: EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Color(0xff1b1e1f),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.blue.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(
                    _selectedImage!,
                    height: 60,
                    width: 60,
                    fit: BoxFit.cover,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Image selected',
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w500),
                      ),
                      Text(
                        _selectedImage!.path.split('/').last,
                        style: TextStyle(color: Colors.grey, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.close, color: Colors.red),
                  onPressed: () {
                    setState(() {
                      _selectedImage = null;
                    });
                  },
                ),
              ],
            ),
          ),

        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Color(0xff232627),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: IconButton(
                  icon: Icon(Icons.image, color: Colors.white),
                  onPressed: _isSending ? null : _showImageSourceDialog,
                ),
              ),
              SizedBox(width: 8),
              Expanded(
                child: TextFormField(
                  controller: _messageController,
                  cursorColor: Colors.grey,
                  style: TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    labelText: _selectedImage != null ? "Describe the image..." : "Ask Anything",
                    labelStyle: TextStyle(color: Colors.grey),
                    filled: true,
                    fillColor: Color(0xff1b1e1f),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  onFieldSubmitted: (_) => _sendMessage(),
                  enabled: !_isSending,
                  maxLines: null,
                ),
              ),
              SizedBox(width: 8),
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: Color(0xff232627),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: IconButton(
                  icon: _isSending
                      ? SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                      : Icon(Icons.send, color: Colors.white),
                  onPressed: _isSending ? null : _sendMessage,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Color(0xff000000),
      drawer: _buildDrawer(),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 10, left: 15),
              child: Align(
                alignment: Alignment.topLeft,
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: Color(0xff1b1e1f),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: GestureDetector(
                      onTap: () => _scaffoldKey.currentState?.openDrawer(),
                      child: Icon(
                        Icons.menu,
                        color: Colors.grey,
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            if (_messages.isEmpty)
              Expanded(
                child: SingleChildScrollView(
                  child: _buildWelcomeContent(),
                ),
              )
            else
              _buildChatArea(),

            _buildMessageInput(),
          ],
        ),
      ),
    );
  }
}