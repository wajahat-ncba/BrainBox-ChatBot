import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

// Import your ApiConfig file - adjust the path as needed
import '../config/api_config.dart';

class ChatService {
  // Use your ApiConfig instead of hardcoded values
  final String _apiKey = ApiConfig.claudeApiKey;
  final String _baseUrl = '${ApiConfig.claudeBaseUrl}/messages';
  final Uuid _uuid = Uuid();

  static const String _chatsKey = 'brainbox_chats';
  static const String _messagesPrefix = 'brainbox_messages_';
  static const String _currentChatKey = 'current_chat_id';

  /// Creates a new chat session
  Future<String> createNewChat(String userId, String title) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final chatId = _uuid.v4();

      // Get existing chats
      final chatsJson = prefs.getString(_chatsKey) ?? '[]';
      final List<dynamic> chats = jsonDecode(chatsJson);

      // Add new chat
      final newChat = {
        'id': chatId,
        'title': title,
        'createdAt': DateTime.now().toIso8601String(),
        'updatedAt': DateTime.now().toIso8601String(),
        'messageCount': 0,
        'userId': userId,
      };

      chats.insert(0, newChat); // Add to beginning

      // Save updated chats
      await prefs.setString(_chatsKey, jsonEncode(chats));
      await prefs.setString(_currentChatKey, chatId);

      print('New chat created: $chatId');
      return chatId;
    } catch (e) {
      throw Exception('Failed to create chat: $e');
    }
  }

  /// Gets all chat sessions for a user
  Future<List<Map<String, dynamic>>> getUserChats(String userId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final chatsJson = prefs.getString(_chatsKey) ?? '[]';
      final List<dynamic> allChats = jsonDecode(chatsJson);

      // Filter chats for this user
      final userChats = allChats
          .where((chat) => chat['userId'] == userId)
          .map((chat) => Map<String, dynamic>.from(chat))
          .toList();

      print('Loaded ${userChats.length} chats for user: $userId');
      return userChats;
    } catch (e) {
      print('Error loading chats: $e');
      return [];
    }
  }

  /// Gets the current chat ID
  Future<String?> getCurrentChatId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_currentChatKey);
  }

  /// Sets the current chat ID
  Future<void> setCurrentChatId(String chatId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_currentChatKey, chatId);
  }

  /// Deletes all chats for current user
  Future<void> clearAllChats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final chatsJson = prefs.getString(_chatsKey) ?? '[]';
      final List<dynamic> allChats = jsonDecode(chatsJson);

      // Delete message data and images for each chat
      for (var chat in allChats) {
        final chatId = chat['id'];
        await _deleteChatMessagesAndImages(chatId);
      }

      // Clear all chats
      await prefs.setString(_chatsKey, '[]');
      await prefs.remove(_currentChatKey);

      print('All chats cleared');
    } catch (e) {
      throw Exception('Failed to clear chats: $e');
    }
  }

  /// Deletes a specific chat
  Future<void> deleteChat(String userId, String chatId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final chatsJson = prefs.getString(_chatsKey) ?? '[]';
      final List<dynamic> allChats = jsonDecode(chatsJson);

      // Remove the specific chat
      allChats.removeWhere((chat) => chat['id'] == chatId && chat['userId'] == userId);

      // Save updated chats
      await prefs.setString(_chatsKey, jsonEncode(allChats));

      // Delete messages and images for this chat
      await _deleteChatMessagesAndImages(chatId);

      print('Chat deleted: $chatId');
    } catch (e) {
      throw Exception('Failed to delete chat: $e');
    }
  }

  /// Copies image to app directory and returns new path
  Future<String> _saveImageLocally(String originalPath) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final imagesDir = Directory('${directory.path}/brainbox_images');

      // Create images directory if it doesn't exist
      if (!await imagesDir.exists()) {
        await imagesDir.create(recursive: true);
      }

      // Generate unique filename
      final extension = originalPath.split('.').last;
      final fileName = '${_uuid.v4()}.$extension';
      final newPath = '${imagesDir.path}/$fileName';

      // Copy image to app directory
      final originalFile = File(originalPath);
      await originalFile.copy(newPath);

      print('Image saved locally: $newPath');
      return newPath;
    } catch (e) {
      print('Error saving image: $e');
      return originalPath; // Return original path if copy fails
    }
  }

  /// Sends a text-only message to Claude
  Future<String> sendMessage({
    required String message,
    required String chatId,
    required String userId,
  }) async {
    try {
      // Save user message locally
      await _saveMessageLocally(
        chatId: chatId,
        content: message,
        role: 'user',
      );

      // Send to Claude API
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {
          'Content-Type': 'application/json',
          'x-api-key': _apiKey,
          'anthropic-version': ApiConfig.anthropicVersion,
        },
        body: jsonEncode({
          'model': 'claude-3-haiku-20240307',
          'max_tokens': 1000,
          'messages': [
            {
              'role': 'user',
              'content': message,
            }
          ],
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final aiResponse = data['content'][0]['text'];

        // Save AI response locally
        await _saveMessageLocally(
          chatId: chatId,
          content: aiResponse,
          role: 'assistant',
        );

        // Update chat timestamp
        await _updateChatTimestamp(chatId);

        return aiResponse;
      } else {
        final errorData = jsonDecode(response.body);
        throw Exception('API Error: ${response.statusCode} - ${errorData['error']['message'] ?? response.body}');
      }
    } catch (e) {
      throw Exception('Failed to send message: $e');
    }
  }

  /// Sends a message with image to Claude
  Future<String> sendMessageWithImage({
    required String message,
    required String imagePath,
    required String chatId,
    required String userId,
  }) async {
    try {
      // Save image locally first
      final localImagePath = await _saveImageLocally(imagePath);

      // Convert image to base64 for API
      final imageFile = File(imagePath);
      if (!await imageFile.exists()) {
        throw Exception('Image file not found');
      }

      final imageBytes = await imageFile.readAsBytes();
      final base64Image = base64Encode(imageBytes);
      final mimeType = _getImageMimeType(imagePath);

      // Check image size
      if (imageBytes.length > 5 * 1024 * 1024) {
        throw Exception('Image too large. Please select a smaller image.');
      }

      // Save user message with image locally
      await _saveMessageLocally(
        chatId: chatId,
        content: message,
        role: 'user',
        hasImage: true,
        imagePath: localImagePath,
      );

      // Prepare content for Claude API
      List<dynamic> contentParts = [];

      if (message.isNotEmpty) {
        contentParts.add({
          "type": "text",
          "text": message
        });
      }

      contentParts.add({
        "type": "image",
        "source": {
          "type": "base64",
          "media_type": mimeType,
          "data": base64Image
        }
      });

      // Send to Claude API
      final response = await http.post(
        Uri.parse(_baseUrl),
        headers: {
          'Content-Type': 'application/json',
          'x-api-key': _apiKey,
          'anthropic-version': ApiConfig.anthropicVersion,
        },
        body: jsonEncode({
          'model': 'claude-3-haiku-20240307',
          'max_tokens': 1000,
          'messages': [
            {
              'role': 'user',
              'content': contentParts,
            }
          ],
        }),
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final aiResponse = data['content'][0]['text'];

        // Save AI response locally
        await _saveMessageLocally(
          chatId: chatId,
          content: aiResponse,
          role: 'assistant',
        );

        // Update chat timestamp
        await _updateChatTimestamp(chatId);

        return aiResponse;
      } else {
        final errorData = jsonDecode(response.body);
        throw Exception('API Error: ${response.statusCode} - ${errorData['error']['message'] ?? response.body}');
      }
    } catch (e) {
      throw Exception('Failed to send message with image: $e');
    }
  }

  /// Gets messages from a specific chat
  Future<List<Map<String, dynamic>>> getChatMessages(String userId, String chatId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final messagesJson = prefs.getString('$_messagesPrefix$chatId') ?? '[]';
      final List<dynamic> messages = jsonDecode(messagesJson);

      return messages.map((msg) => Map<String, dynamic>.from(msg)).toList();
    } catch (e) {
      print('Error loading messages: $e');
      return [];
    }
  }

  /// Saves a message locally
  Future<void> _saveMessageLocally({
    required String chatId,
    required String content,
    required String role,
    bool hasImage = false,
    String? imagePath,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final messagesKey = '$_messagesPrefix$chatId';
      final messagesJson = prefs.getString(messagesKey) ?? '[]';
      final List<dynamic> messages = jsonDecode(messagesJson);

      // Add new message
      final newMessage = {
        'id': _uuid.v4(),
        'content': content,
        'role': role,
        'timestamp': DateTime.now().toIso8601String(),
        'hasImage': hasImage,
        'imagePath': imagePath,
      };

      messages.add(newMessage);

      // Save updated messages
      await prefs.setString(messagesKey, jsonEncode(messages));

      print('Message saved locally for chat: $chatId');
    } catch (e) {
      print('Error saving message: $e');
    }
  }

  /// Updates chat timestamp and message count
  Future<void> _updateChatTimestamp(String chatId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final chatsJson = prefs.getString(_chatsKey) ?? '[]';
      final List<dynamic> chats = jsonDecode(chatsJson);

      // Find and update the specific chat
      for (var chat in chats) {
        if (chat['id'] == chatId) {
          chat['updatedAt'] = DateTime.now().toIso8601String();

          // Count messages
          final messagesJson = prefs.getString('$_messagesPrefix$chatId') ?? '[]';
          final List<dynamic> messages = jsonDecode(messagesJson);
          chat['messageCount'] = messages.length;
          break;
        }
      }

      // Save updated chats
      await prefs.setString(_chatsKey, jsonEncode(chats));
    } catch (e) {
      print('Error updating chat timestamp: $e');
    }
  }

  /// Deletes messages and images for a chat
  Future<void> _deleteChatMessagesAndImages(String chatId) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Get messages to delete associated images
      final messagesJson = prefs.getString('$_messagesPrefix$chatId') ?? '[]';
      final List<dynamic> messages = jsonDecode(messagesJson);

      // Delete image files
      for (var message in messages) {
        if (message['hasImage'] == true && message['imagePath'] != null) {
          final imageFile = File(message['imagePath']);
          if (await imageFile.exists()) {
            await imageFile.delete();
            print('Deleted image: ${message['imagePath']}');
          }
        }
      }

      // Delete messages data
      await prefs.remove('$_messagesPrefix$chatId');

      print('Deleted messages and images for chat: $chatId');
    } catch (e) {
      print('Error deleting chat data: $e');
    }
  }

  /// Helper method to get image MIME type
  String _getImageMimeType(String path) {
    final extension = path.toLowerCase().split('.').last;
    switch (extension) {
      case 'png':
        return 'image/png';
      case 'jpg':
      case 'jpeg':
        return 'image/jpeg';
      case 'gif':
        return 'image/gif';
      case 'webp':
        return 'image/webp';
      case 'bmp':
        return 'image/bmp';
      default:
        return 'image/jpeg';
    }
  }

  /// Validates image file
  bool isValidImageFile(String path) {
    final extension = path.toLowerCase().split('.').last;
    return ['png', 'jpg', 'jpeg', 'gif', 'webp', 'bmp'].contains(extension);
  }

  /// Checks if API key is configured
  bool isApiKeyConfigured() {
    return _apiKey != 'your-claude-api-key-here' && _apiKey.isNotEmpty;
  }

  /// Gets storage usage information
  Future<Map<String, dynamic>> getStorageInfo() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final chatsJson = prefs.getString(_chatsKey) ?? '[]';
      final List<dynamic> chats = jsonDecode(chatsJson);

      int totalMessages = 0;
      int totalImages = 0;

      for (var chat in chats) {
        final chatId = chat['id'];
        final messagesJson = prefs.getString('$_messagesPrefix$chatId') ?? '[]';
        final List<dynamic> messages = jsonDecode(messagesJson);

        totalMessages += messages.length;
        totalImages += messages.where((msg) => msg['hasImage'] == true).length;
      }

      return {
        'totalChats': chats.length,
        'totalMessages': totalMessages,
        'totalImages': totalImages,
      };
    } catch (e) {
      return {
        'totalChats': 0,
        'totalMessages': 0,
        'totalImages': 0,
      };
    }
  }

  /// Updates chat title
  Future<void> updateChatTitle(String chatId, String newTitle) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final chatsJson = prefs.getString(_chatsKey) ?? '[]';
      final List<dynamic> chats = jsonDecode(chatsJson);

      // Find and update the specific chat
      for (var chat in chats) {
        if (chat['id'] == chatId) {
          chat['title'] = newTitle;
          chat['updatedAt'] = DateTime.now().toIso8601String();
          break;
        }
      }

      // Save updated chats
      await prefs.setString(_chatsKey, jsonEncode(chats));

      print('Chat title updated: $chatId -> $newTitle');
    } catch (e) {
      throw Exception('Failed to update chat title: $e');
    }
  }
}