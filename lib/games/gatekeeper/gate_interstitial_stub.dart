class GateInterstitial {
  GateInterstitial._();
  static final GateInterstitial instance = GateInterstitial._();
  bool get isReady => false;
  Future<void> preload() async {}
  Future<bool> showIfReady() async => false;
  void dispose() {}
}
