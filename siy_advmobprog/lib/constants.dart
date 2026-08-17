import 'package:flutter_dotenv/flutter_dotenv.dart';

String get host => dotenv.env['HOST'] ?? 'https://dummyjson.com';

// changing value if wanted to display another cart
const int cartUserId = 2;
