import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../game/consent.dart';

/// ============================================================================
/// НИЖНИЙ РЕКЛАМНЫЙ БАННЕР (AdMob)
/// ============================================================================
///
/// Адаптивный баннер во всю ширину внизу экрана. На web/desktop рекламы нет —
/// слот схлопывается в ноль ([SizedBox.shrink]). На Android/iOS слот сразу
/// резервирует высоту будущего баннера и показывает брендовый плейсхолдер, пока
/// реклама грузится (или если не заполнилась) — поэтому вёрстка выше не прыгает.
///
/// Рекламу грузим ТОЛЬКО после получения согласия ([Consent.canRequestAds] —
/// UMP-форма и, на iOS, ATT). До согласия висит плейсхолдер.
///
/// ⚠️ СЕЙЧАС — ТЕСТОВЫЕ рекламные блоки Google. Перед публикацией:
///   1) заменить [_androidUnitId]/[_iosUnitId] на боевые из своего AdMob-аккаунта;
///   2) прописать боевой APPLICATION_ID в android/app/src/main/AndroidManifest.xml
///      (meta-data com.google.android.gms.ads.APPLICATION_ID) и в
///      ios/Runner/Info.plist (GADApplicationIdentifier).
/// Показ БОЕВОЙ рекламы на своём устройстве (без регистрации тест-девайса) =
/// «invalid traffic» и риск блокировки аккаунта AdMob — поэтому в разработке
/// строго тестовые блоки.
class BottomBanner extends StatefulWidget {
  const BottomBanner({super.key});

  // Тестовые блоки Google — безопасны и всегда отдают тестовую рекламу.
  static const _androidUnitId = 'ca-app-pub-3940256099942544/6300978111';
  static const _iosUnitId = 'ca-app-pub-3940256099942544/2934735716';

  /// Поддерживается ли реклама на текущей платформе (только Android/iOS).
  static bool get supported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static String get _unitId =>
      defaultTargetPlatform == TargetPlatform.iOS ? _iosUnitId : _androidUnitId;

  @override
  State<BottomBanner> createState() => _BottomBannerState();
}

class _BottomBannerState extends State<BottomBanner> with WidgetsBindingObserver {
  BannerAd? _ad;
  AdSize? _size; // известен до сетевой загрузки — резервируем высоту слота
  bool _loaded = false;
  Orientation? _adOrientation; // ориентация, под которую собран текущий баннер
  int _loadToken = 0; // отсекает устаревшие загрузки при повороте экрана

  @override
  void initState() {
    super.initState();
    // Слушаем изменения метрик (в т.ч. поворот экрана) — при смене ориентации
    // перезагружаем баннер под неё (в ландшафте он ниже).
    WidgetsBinding.instance.addObserver(this);
    // Ждём согласия (UMP/ATT): рекламу грузим только когда оно получено.
    Consent.canRequestAds.addListener(_maybeLoad);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeLoad(); // тут доступен MediaQuery (нужен для ширины баннера)
  }

  /// Поворот экрана (и любые изменения метрик). Если ориентация сменилась —
  /// перезагружаем баннер под неё: заякоренный адаптивный баннер в ландшафте
  /// заметно ниже, чем в портрете, и перестаёт съедать высоту короткого экрана.
  /// Ориентацию берём из View, а не из MediaQuery: на кадре поворота
  /// MediaQuery может ещё отдавать прежнюю ориентацию.
  @override
  void didChangeMetrics() {
    if (!mounted || _adOrientation == null) return; // первичное — за _maybeLoad
    final s = View.of(context).physicalSize;
    final orientation =
        s.width >= s.height ? Orientation.landscape : Orientation.portrait;
    if (orientation != _adOrientation) _loadAd();
  }

  /// Грузим баннер, когда платформа поддерживает рекламу И согласие уже получено
  /// (Consent.canRequestAds) — и ещё ни разу не грузили. До этого — плейсхолдер.
  void _maybeLoad() {
    if (BottomBanner.supported &&
        _adOrientation == null && // ещё ни разу не грузили
        Consent.canRequestAds.value &&
        mounted) {
      _loadAd();
    }
  }

  Future<void> _loadAd() async {
    // Ширину/ориентацию берём из View (а не MediaQuery) — надёжно и на кадре
    // поворота, когда MediaQuery может отставать.
    final view = View.of(context);
    final logical = view.physicalSize / view.devicePixelRatio;
    final width = logical.width.truncate();
    _adOrientation = logical.width >= logical.height
        ? Orientation.landscape
        : Orientation.portrait;
    final token = ++_loadToken; // поворот во время загрузки обесценит этот запрос
    // Адаптивный «заякоренный» баннер: высота подбирается под ширину экрана.
    // Ориентацию НЕ передаём — SDK берёт ТЕКУЩУЮ ориентацию устройства и считает
    // высоту под неё (в ландшафте ниже). Размер возвращается СРАЗУ (без сети) —
    // фиксируем высоту слота ещё до сетевой загрузки, чтобы вёрстка не «прыгала».
    final size =
        await AdSize.getCurrentOrientationAnchoredAdaptiveBannerAdSize(width);
    if (size == null || !mounted || token != _loadToken) return;
    final old = _ad;
    setState(() {
      _ad = null; // на кадр показываем плейсхолдер уже НОВОЙ (нужной) высоты
      _loaded = false;
      _size = size; // резервируем корректную высоту слота под ориентацию
    });
    old?.dispose(); // прежний баннер (если был) больше не нужен
    final ad = BannerAd(
      adUnitId: BottomBanner._unitId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (loadedAd) {
          if (mounted && token == _loadToken) {
            setState(() => _loaded = true);
          } else {
            loadedAd.dispose(); // устарел (был поворот) — выбрасываем
          }
        },
        onAdFailedToLoad: (failedAd, error) {
          failedAd.dispose();
          // No-fill/ошибка: остаёмся на плейсхолдере той же высоты (без прыжка).
          if (mounted && token == _loadToken) setState(() => _ad = null);
        },
      ),
    );
    _ad = ad;
    await ad.load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Consent.canRequestAds.removeListener(_maybeLoad);
    _ad?.dispose();
    super.dispose();
  }

  // Высота слота-заглушки ≈ высоте адаптивного баннера — чтобы вёрстка не
  // «прыгала» при появлении/пропадании рекламы.
  static const double _placeholderHeight = 56;

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (!BottomBanner.supported) {
      return const SizedBox.shrink(); // web/desktop — рекламы нет, места не занимаем
    }
    // SafeArea(top:false) — держим слот над системной навигацией.
    return SafeArea(
      top: false,
      child: (ad != null && _loaded)
          ? _adSlot(ad)
          : _placeholder(), // no-fill / ещё грузится: аккуратная заглушка
    );
  }

  Widget _adSlot(BannerAd ad) => Container(
        color: const Color(0xFFE9F2FB),
        alignment: Alignment.center,
        width: double.infinity,
        height: ad.size.height.toDouble(),
        child: SizedBox(
          width: ad.size.width.toDouble(),
          height: ad.size.height.toDouble(),
          child: AdWidget(ad: ad),
        ),
      );

  /// Пока рекламы нет (грузится или no-fill) слот не пустует: тонкая брендовая
  /// полоса ТОЙ ЖЕ высоты, что и будущий баннер (высота известна заранее) — при
  /// появлении рекламы вёрстка не прыгает. На устройстве с заполнением её
  /// заменит настоящий баннер.
  Widget _placeholder() => Container(
        color: const Color(0xFFE9F2FB),
        alignment: Alignment.center,
        width: double.infinity,
        height: _size?.height.toDouble() ?? _placeholderHeight,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: const Color(0xFFF15A34),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'Cubeway',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Color(0xFF6B93BB),
                letterSpacing: 0.3,
              ),
            ),
          ],
        ),
      );
}
