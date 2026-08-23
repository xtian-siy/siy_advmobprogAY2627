import 'package:flutter_dotenv/flutter_dotenv.dart';

String get host {
  final rawHost = dotenv.env['HOST'] ?? 'https://dummyjson.com';
  if (rawHost.startsWith('http://')) {
    return rawHost.replaceFirst('http://', 'https://');
  }
  return rawHost;
}

// changing value if wanted to display another cart
const int cartUserId = 2;

