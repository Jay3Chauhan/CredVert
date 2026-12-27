import 'dart:convert';

/// One server-sent event.
class ServerEvent {
  final String name;
  final Map<String, dynamic> data;

  const ServerEvent(this.name, this.data);
}

/// Reads server-sent events. Keep-alive lines start with ":" and are skipped.
Stream<ServerEvent> parseServerEvents(Stream<List<int>> bytes) async* {
  var name = 'message';
  final data = StringBuffer();
  final lines = bytes.cast<List<int>>().transform(utf8.decoder).transform(const LineSplitter());
  await for (final line in lines) {
    if (line.isEmpty) {
      if (data.isNotEmpty) {
        yield ServerEvent(name, jsonDecode(data.toString()) as Map<String, dynamic>);
      }
      name = 'message';
      data.clear();
    } else if (line.startsWith('event:')) {
      name = line.substring(6).trim();
    } else if (line.startsWith('data:')) {
      data.write(line.substring(5).trim());
    }
  }
}
