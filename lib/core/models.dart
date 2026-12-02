// BeeShell — umumiy modellar (ustoz va o'quvchi ikkala tomon ham ishlatadi).

/// O'quvchi kompyuteri haqidagi ma'lumot (ustoz tomonida ko'rinadi).
class PcInfo {
  final String id; // doimiy ID (IP o'zgarsa ham o'zgarmaydi)
  String name; // masalan "1-PC"
  String host; // Windows kompyuter nomi
  String mac; // Wake-on-LAN uchun
  String address; // oxirgi ko'rilgan IP
  int port;
  String roomId; // qaysi xonaga tegishli ("" = hali xonada emas)

  PcInfo({
    required this.id,
    this.name = '',
    this.host = '',
    this.mac = '',
    this.address = '',
    this.port = 0,
    this.roomId = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'host': host,
        'mac': mac,
        'roomId': roomId,
      };

  factory PcInfo.fromJson(Map<String, dynamic> j) => PcInfo(
        id: j['id'] ?? '',
        name: j['name'] ?? '',
        host: j['host'] ?? '',
        mac: j['mac'] ?? '',
        roomId: j['roomId'] ?? '',
      );
}

/// Xona (sinf): nom va unga tegishli kompyuterlar.
class Room {
  final String id;
  String name;
  Room({required this.id, required this.name});

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
  factory Room.fromJson(Map<String, dynamic> j) =>
      Room(id: j['id'] ?? '', name: j['name'] ?? 'Класс');
}

/// Ekran translyatsiya rejimi.
enum BroadcastMode { window, full }

/// Xabar turlari (protokol).
class MsgType {
  // o'quvchi -> ustoz
  static const hello = 'hello';
  static const thumb = 'thumb';
  static const frame = 'frame';
  static const pong = 'pong';
  static const cmdResult = 'cmdResult';
  static const state = 'state';

  // ustoz -> o'quvchi
  static const welcome = 'welcome';
  static const ping = 'ping';
  static const live = 'live'; // {on}
  static const lock = 'lock'; // {on}
  static const message = 'message'; // {text}
  static const bcastStart = 'bcastStart'; // {mode}
  static const bcastFrame = 'bcastFrame'; // {jpg}
  static const bcastStop = 'bcastStop';
  static const input = 'input'; // {k, ...}
  static const fileStart = 'fileStart'; // {name, size, id}
  static const fileChunk = 'fileChunk'; // {id, data}
  static const fileEnd = 'fileEnd'; // {id}
  static const openUrl = 'openUrl'; // {url}
  static const run = 'run'; // {cmd, system}
  static const power = 'power'; // {action}
  static const rename = 'rename'; // {name}
}
