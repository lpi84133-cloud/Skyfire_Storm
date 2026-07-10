import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import '../app_assets.dart';
import '../wire/masked_http.dart';
import '../wire/signal_scout.dart';
import '../wire/storm_locker.dart';
import '../wire/thunder_bell.dart';
import 'skyless_screen.dart';

/// Full-screen WebView for gray content: forged UA, both orientations,
/// immersive system UI, external-scheme hand-off, redirect-loop recovery,
/// connectivity guard, warm push link loading, native file uploads,
/// third-party cookies, autoplay video, and safe-area + keyboard JS fixes.
class PortalScreen extends StatefulWidget {
  const PortalScreen({
    super.key,
    required this.link,
    required this.locker,
    required this.bell,
    required this.scout,
  });

  final String link;
  final StormLocker locker;
  final ThunderBell bell;
  final SignalScout scout;

  @override
  State<PortalScreen> createState() => _PortalScreenState();
}

class _PortalScreenState extends State<PortalScreen>
    with WidgetsBindingObserver {
  late final WebViewController _view;
  bool _wheel = true;
  bool _skylessShown = false;
  String? _lastMainFrame;
  int _redirectRetries = 0;
  StreamSubscription<List<ConnectivityResult>>? _pulseSub;
  static const MethodChannel _pickerChannel =
      MethodChannel('skyfire/picker');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setPreferredOrientations(<DeviceOrientation>[
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    _enterImmersive();
    _buildController();

    widget.bell.onLink = (String link) {
      if (mounted) _view.loadRequest(Uri.parse(link));
    };

    _pulseSub = widget.scout.pulse.listen((List<ConnectivityResult> r) {
      if (r.isNotEmpty &&
          r.every((ConnectivityResult e) => e == ConnectivityResult.none)) {
        _openSkyless();
      }
    });
  }

  void _enterImmersive() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _enterImmersive();
  }

  void _buildController() {
    _view = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(sharedNet.banner)
      ..setBackgroundColor(Colors.black)
      ..enableZoom(false)
      ..setNavigationDelegate(NavigationDelegate(
        onPageStarted: (_) {
          if (mounted) setState(() => _wheel = true);
        },
        onPageFinished: (_) {
          if (mounted) setState(() => _wheel = false);
          _redirectRetries = 0;
          _flattenSafeArea();
          _fixKeyboardScroll();
        },
        onWebResourceError: (WebResourceError err) {
          if (err.isForMainFrame != true) return;
          final String d = err.description.toLowerCase();
          final bool loop = d.contains('too_many_redirects') ||
              d.contains('too many redirects') ||
              err.errorCode == -1007 ||
              err.errorCode == -9;
          if (loop && _lastMainFrame != null && _redirectRetries < 3) {
            _redirectRetries++;
            _view.loadRequest(Uri.parse(_lastMainFrame!));
            return;
          }
          _guardSkyless();
        },
        onNavigationRequest: (NavigationRequest req) {
          final Uri? uri = Uri.tryParse(req.url);
          if (uri == null) return NavigationDecision.prevent;
          const Set<String> inApp = <String>{
            'http',
            'https',
            'about',
            'data',
            'blob',
          };
          if (inApp.contains(uri.scheme)) {
            if (req.isMainFrame) _lastMainFrame = req.url;
            return NavigationDecision.navigate;
          }
          _openExternally(uri);
          return NavigationDecision.prevent;
        },
      ));

    _tuneAndroid();
    _view.loadRequest(Uri.parse(widget.link));
  }

  void _tuneAndroid() {
    if (!Platform.isAndroid) return;
    if (_view.platform is! AndroidWebViewController) return;
    final AndroidWebViewController a =
        _view.platform as AndroidWebViewController;

    a.setMediaPlaybackRequiresUserGesture(false);

    a.setOnPlatformPermissionRequest(
      (PlatformWebViewPermissionRequest req) => req.grant(),
    );

    a.setOnShowFileSelector(_pickFiles);

    final AndroidWebViewCookieManager cookies = AndroidWebViewCookieManager(
      AndroidWebViewCookieManagerCreationParams
          .fromPlatformWebViewCookieManagerCreationParams(
        const PlatformWebViewCookieManagerCreationParams(),
      ),
    );
    cookies.setAcceptThirdPartyCookies(a, true);
  }

  Future<List<String>> _pickFiles(FileSelectorParams params) async {
    try {
      final List<Object?>? picked =
          await _pickerChannel.invokeMethod<List<Object?>>('pick', <String, Object>{
        'multiple': params.mode == FileSelectorMode.openMultiple,
        'mimeTypes': params.acceptTypes
            .where((String t) => t.trim().isNotEmpty)
            .toList(),
      });
      if (picked == null) return const <String>[];
      return picked.whereType<String>().toList();
    } catch (_) {
      return const <String>[];
    }
  }

  Future<void> _openExternally(Uri uri) async {
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {}
  }

  Future<void> _guardSkyless() async {
    if (_skylessShown) return;
    final bool online = await widget.scout.canReach();
    if (online) return;
    _openSkyless();
  }

  void _openSkyless() {
    if (_skylessShown || !mounted) return;
    _skylessShown = true;
    final String current = _lastMainFrame ?? widget.link;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => SkylessScreen(
          onRetryBuild: (_) => PortalScreen(
            link: current,
            locker: widget.locker,
            bell: widget.bell,
            scout: widget.scout,
          ),
        ),
      ),
    );
  }

  void _fixKeyboardScroll() {
    _view.runJavaScript(r'''
(function(){
  if (window.__sfKb) return; window.__sfKb = true;
  function isField(el){return el&&(el.tagName==='INPUT'||el.tagName==='TEXTAREA'||el.isContentEditable);}
  function bring(){
    var el=document.activeElement; if(!isField(el))return;
    var vp=window.visualViewport;
    if(vp){
      var r=el.getBoundingClientRect(); var bottom=vp.offsetTop+vp.height;
      if(r.bottom>bottom-20||r.top<vp.offsetTop){el.scrollIntoView({behavior:'auto',block:'nearest'});}
    } else { el.scrollIntoView({behavior:'auto',block:'nearest'}); }
  }
  document.addEventListener('focusin',function(e){ if(isField(e.target)) setTimeout(bring,350); });
  if(window.visualViewport){
    var prev=window.visualViewport.height;
    window.visualViewport.addEventListener('resize',function(){
      var h=window.visualViewport.height; if(h<prev) setTimeout(bring,120); prev=h;
    });
  }
})();
''');
  }

  void _flattenSafeArea() {
    // Zeros-out safe-area CSS custom-properties so sites using
    // env(safe-area-inset-*) don't leave empty bars near the notch.
    // We deliberately do NOT touch padding-left/right or margin on
    // html/body/#app — that would destroy the site's own layout.
    // Only padding-top is removed from known top-chrome wrapper classes
    // that sites add to compensate for status-bar height.
    _view.runJavaScript(r'''
(function(){
  if(window.__sfSa) return; window.__sfSa=true;
  var ID='__sf_sa';
  var CSS=
    ':root{'
      +'--safe-area-inset-top:0px!important;'
      +'--safe-area-inset-right:0px!important;'
      +'--safe-area-inset-bottom:0px!important;'
      +'--safe-area-inset-left:0px!important;'
      +'--sat:0px!important;'
      +'--sar:0px!important;'
      +'--sab:0px!important;'
      +'--sal:0px!important;'
    '}'
    +'.gameview-mobile-header,.app-header,.mobile-header,'
    +'.site-header__top,.header-top,'
    +'[class*="header-top"],[class*="HeaderTop"]{'
      +'padding-top:0!important;'
      +'margin-top:0!important;'
    '}';
  function kbOpen(){
    if(!window.visualViewport) return false;
    return window.visualViewport.height < window.innerHeight * 0.75;
  }
  function apply(){
    if(kbOpen()) return;
    var head=document.head||document.documentElement;
    if(!head) return;
    var m=document.querySelector('meta[name="viewport"]');
    if(m && !/viewport-fit\s*=\s*contain/i.test(m.getAttribute('content')||'')){
      var c=(m.getAttribute('content')||'')
              .replace(/,?\s*viewport-fit\s*=\s*\w+/ig,'').trim();
      m.setAttribute('content', c+(c?', ':'')+'viewport-fit=contain');
    }
    var s=document.getElementById(ID);
    if(!s){ s=document.createElement('style'); s.id=ID; head.appendChild(s); }
    if(s.textContent!==CSS) s.textContent=CSS;
  }
  apply();
  ['pushState','replaceState'].forEach(function(fn){
    var o=history[fn];
    history[fn]=function(){
      var r=o.apply(this,arguments);
      setTimeout(apply,80); setTimeout(apply,400);
      return r;
    };
  });
  window.addEventListener('popstate',function(){ setTimeout(apply,80); });
  setInterval(apply,2500);
})();
''');
  }

  Future<void> _back() async {
    if (await _view.canGoBack()) {
      await _view.goBack();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pulseSub?.cancel();
    widget.bell.onLink = null;
    SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: SystemUiOverlay.values,
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final bool landscape = mq.orientation == Orientation.landscape;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) async {
        if (!didPop) await _back();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            SafeArea(
              bottom: false,
              child: WebViewWidget(controller: _view),
            ),
            if (_wheel && !landscape)
              const ColoredBox(
                color: Color(0x80000000),
                child: Center(
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(
                      Color(AppColors.gold),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
