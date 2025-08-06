class ApiConfig {
  // Replace with your actual Claude API key
  static const String claudeApiKey = 'sk-ant--ee9_4AAA';

  // Claude API endpoint
  static const String claudeBaseUrl = 'https://api.anthropic.com/v1';

  // API version
  static const String anthropicVersion = '2023-06-01';

  // Request timeout
  static const Duration requestTimeout = Duration(seconds: 30);
}