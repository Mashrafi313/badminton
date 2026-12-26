import 'dart:io';

import 'package:badminton_relay/relay.dart';

Future<void> main() async {
  final relay = Relay();
  await relay.start(port: int.parse(Platform.environment['PORT'] ?? '8080'));
  stdout.writeln('Relay is listening on port ${relay.port}');
}
