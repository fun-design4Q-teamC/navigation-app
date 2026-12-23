import 'package:material_ui/material_ui.dart';

/// Figma「バージョン15」から抽出したカラー。
///
/// 画面の地は生成り、文字はオリーブ、操作の塗りはブラウン。
/// 白文字を載せるボタンだけ、コントラスト比 4.5:1 を満たすよう塗りを少し濃くしている。
abstract final class AppColors {
  /// 画面背景 `#FCFAF6`
  static const background = Color(0xFFFCFAF6);

  /// 地図の地 `#FEFAE0`
  static const mapSurface = Color(0xFFFEFAE0);

  /// 本文・見出し・タブ `#586B43`
  static const textPrimary = Color(0xFF586B43);

  /// 補助文字。バージョン15では本文と同じオリーブを使う
  static const textSecondary = Color(0xFF586B43);

  /// メインブラウン。ピン、選択中タブ、アクセント `#A67C52`
  static const brown = Color(0xFFA67C52);

  /// 白文字ボタン用のブラウン。`#A67C52` だと白との比が 3.73 のため `#986E44` に調整
  static const brownButton = Color(0xFF986E44);

  /// ブラウンの上に載せる文字
  static const onBrown = Color(0xFFFFFFFF);

  /// 検索バー・カード・シート `#FAF6F0`
  static const surfaceMuted = Color(0xFFFAF6F0);

  /// 写真フレーム・履歴カード `#FAF6F0`
  static const surfaceCard = Color(0xFFFAF6F0);

  /// 統計チップ・設定グループ `#FAF6F0`
  static const surfaceRaised = Color(0xFFFAF6F0);

  /// カメラ起動など副ボタン `#A67C52`
  static const surfaceButton = Color(0xFFA67C52);

  /// 旅スタイル診断バナー `#FAF6F0`
  static const surfaceBanner = Color(0xFFFAF6F0);

  /// 選択ピル。設定タブの選択中アイコン背景 `#A67C52`
  static const surfaceHighlight = Color(0xFFA67C52);

  /// カードや検索バーの枠線 `#D5C3B0`
  static const border = Color(0xFFD5C3B0);

  /// 写真の内側プレースホルダー `#FEFAE0`
  static const photoPlaceholder = Color(0xFFFEFAE0);

  /// 地図ピンの印 `#BC6C25`
  static const pin = Color(0xFFBC6C25);

  /// 区切り線・タブバー罫線 `#E3DDD3`
  static const divider = Color(0xFFE3DDD3);

  /// カードのドロップシャドウ。`#494038` の 17%
  static const shadow = Color(0x2B494038);

  /// 現在地のハロー。`#D5BDAF` の 24%
  static const locationHalo = Color(0x3DD5BDAF);

  /// 成功。照合通過のカードとアイコン `#4F7A45`
  static const success = Color(0xFF4F7A45);

  /// 通過カードの地 `#E5F0DC`
  static const successSurface = Color(0xFFE5F0DC);

  /// 通過カードの枠 `#8FB07A`
  static const successBorder = Color(0xFF8FB07A);

  /// エラー。生成り背景で読めるよう濃くした茶
  static const error = Color(0xFF8F3D1F);

  static const white = Color(0xFFFFFFFF);
}
