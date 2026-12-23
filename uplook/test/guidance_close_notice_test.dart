import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:uplook/core/services/notification_service.dart';

void main() {
  test('案内中の閉じる通知は再開するまで一度だけ送れる', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final notice = container.read(guidanceCloseNoticeProvider.notifier);
    expect(notice.alreadySent, isFalse);

    notice.markSent();
    expect(notice.alreadySent, isTrue);
    expect(container.read(guidanceCloseNoticeProvider), isTrue);

    notice.markSent();
    expect(notice.alreadySent, isTrue);

    notice.reset();
    expect(notice.alreadySent, isFalse);
  });
}
