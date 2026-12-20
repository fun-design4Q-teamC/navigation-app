/// ヘルプ回数から旅スタイル診断を決める。
String diagnoseTripStyle(int helpCount) {
  if (helpCount <= 0) {
    return 'マイペース散策家';
  }
  if (helpCount <= 2) {
    return 'バランス探検家';
  }
  return '慎重派トラベラー';
}
