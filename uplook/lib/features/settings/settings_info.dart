/// 設定画面で使うアプリ情報の文言。
abstract final class SettingsInfo {
  static const appVersionLabel = 'uplook v1.0.0';

  static const howToSteps = <HowToStep>[
    HowToStep(
      number: '1',
      title: '目的地を選ぶ',
      body: '地図から行き先を選びます。案内に沿って、目印の景色を撮影します。',
    ),
    HowToStep(
      number: '2',
      title: '見本写真を探す',
      body: '案内画面の見本写真と同じ景色を探して歩きます。',
    ),
    HowToStep(
      number: '3',
      title: '長押しオーバーレイで撮影',
      body: '「重ねる」を長押しして見本を重ね、シャッターで撮影します。',
    ),
    HowToStep(
      number: '4',
      title: '旅の記録を振り返る',
      body: '歩いたルートと写真は、ゴール後と履歴から確認できます。',
    ),
  ];

  static const announcements = <Announcement>[
    Announcement(
      date: '2026年12月21日',
      title: 'uplook を公開しました',
      body: '景色の見本を手がかりに、函館のチェックポイントを巡る撮影×徒歩ナビです。',
    ),
    Announcement(
      date: '2026年12月21日',
      title: '函館エリアに対応',
      body: '元町・ベイエリア周辺のスポットと見本写真から案内を始められます。',
    ),
  ];

  static const terms = '''
uplook 利用規約

この画面は利用規約の掲載予定箇所です。正式な規約はサービス公開時に掲載します。

1. 本アプリは、函館エリアの徒歩案内と景色の撮影を楽しむための試作です。
2. 位置情報とカメラは、現在地の案内とチェックポイントの照合に使います。
3. 撮影した写真と旅の記録は、端末内に保存されます。
4. 案内は目安です。交通ルールと周囲の安全を優先して歩いてください。
5. 地図・写真・経路の表示には外部サービスを利用します。通信状況により表示が遅れることがあります。
''';
}

class HowToStep {
  const HowToStep({
    required this.number,
    required this.title,
    required this.body,
  });

  final String number;
  final String title;
  final String body;
}

class Announcement {
  const Announcement({
    required this.date,
    required this.title,
    required this.body,
  });

  final String date;
  final String title;
  final String body;
}
