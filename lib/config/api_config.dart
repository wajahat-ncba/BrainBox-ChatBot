class ApiConfig {
  // Replace with your actual Claude API key
  static const String claudeApiKey = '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';

  // Claude API endpoint
  static const String claudeBaseUrl = 'https://api.anthropic.com/v1';

  // API version
  static const String anthropicVersion = '2023-06-01';

  // Request timeout
  static const Duration requestTimeout = Duration(seconds: 30);
}