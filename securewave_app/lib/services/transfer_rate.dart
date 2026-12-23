/// Rate between two cumulative samples from the same verified session.
class TransferRate {
  Duration? _time;
  int _received = 0, _sent = 0;
  int? down, up;

  void reset() {
    _time = null;
    down = up = null;
  }

  void sample(Duration elapsed, int received, int sent) {
    final last = _time;
    final micros = last == null ? 0 : (elapsed - last).inMicroseconds;
    if (micros <= 0 || received < _received || sent < _sent) {
      reset();
    } else {
      int perSecond(int delta) =>
          (delta * Duration.microsecondsPerSecond / micros).round();
      down = perSecond(received - _received);
      up = perSecond(sent - _sent);
    }
    _time = elapsed;
    _received = received;
    _sent = sent;
  }
}
