import 'dart:convert';
import 'dart:io';

Future<Map<String, String>> getEnvironmentConfig() async {
  final envFile = File('.env');

  if (!await envFile.exists()) {
    throw Exception('Missing .env file');
  }

  final config = <String, String>{};

  final lines = await envFile.readAsLines();

  for (final line in lines) {
    if (line.trim().isEmpty || line.startsWith('#')) {
      continue;
    }

    final separatorIndex = line.indexOf('=');

    if (separatorIndex == -1) continue;

    final key = line.substring(0, separatorIndex).trim();
    final value = line.substring(separatorIndex + 1).trim();

    config[key] = value;
  }

  return config;
}

Map<String, dynamic> createRequestPayload({
  required String model,
  required String prompt,
}) {
  return {
    'model': model,
    'max_tokens': 300,
    'messages': [
      {
        'role': 'user',
        'content': prompt,
      }
    ]
  };
}

Future<String> requestCompletion(String prompt) async {
  final config = await getEnvironmentConfig();

  final apiKey = config['OPENROUTER_API_KEY'];
  final modelName = config['MODEL_NAME'];

  const endpoint =
      'https://openrouter.ai/api/v1/chat/completions';

  if (apiKey == null || modelName == null) {
    throw Exception('Missing required environment variables');
  }

  final client = HttpClient();

  try {
    final request = await client.postUrl(Uri.parse(endpoint));

    request.headers.set(
      HttpHeaders.authorizationHeader,
      'Bearer $apiKey',
    );

    request.headers.set(
      HttpHeaders.contentTypeHeader,
      'application/json',
    );

    final payload = createRequestPayload(
      model: modelName,
      prompt: prompt,
    );

    request.write(jsonEncode(payload));

    final response = await request.close();

    final rawResponse = await response
        .transform(utf8.decoder)
        .join();

    if (response.statusCode != 200) {
      throw Exception(
        'API Error (${response.statusCode}): $rawResponse',
      );
    }

    final decoded = jsonDecode(rawResponse);

    return decoded['choices'][0]['message']['content'];
  } finally {
    client.close();
  }
}

void validateArguments(List<String> arguments) {
  if (arguments.isEmpty) {
    throw Exception(
      'Please provide a prompt.\nExample:\ndart run main.dart "Hello AI"',
    );
  }
}

Future<void> main(List<String> arguments) async {
  try {
    validateArguments(arguments);

    final prompt = arguments.join(' ');

    final response = await requestCompletion(prompt);

    stdout.writeln('\nAI Response:\n');
    stdout.writeln(response);
  } catch (error) {
    stderr.writeln('\nError: $error');
  }
}
