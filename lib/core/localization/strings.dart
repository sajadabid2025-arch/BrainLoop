import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';

const languageNames = <String, String>{
  'en': 'English',
  'fa': 'دری / فارسی',
  'ps': 'پښتو',
  'ar': 'العربية',
  'ur': 'اردو',
  'es': 'Español',
  'pt': 'Português',
  'fr': 'Français',
  'de': 'Deutsch',
  'it': 'Italiano',
  'nl': 'Nederlands',
  'tr': 'Türkçe',
  'ru': 'Русский',
  'pl': 'Polski',
  'id': 'Bahasa Indonesia',
  'vi': 'Tiếng Việt',
  'hi': 'हिन्दी',
  'bn': 'বাংলা',
  'ja': '日本語',
  'ko': '한국어',
  'zh': '简体中文',
};

bool isRtl(String language) =>
    const {'fa', 'ps', 'ar', 'ur'}.contains(language);
TextDirection directionFor(String language) =>
    isRtl(language) ? TextDirection.rtl : TextDirection.ltr;

const _english = <String, String>{
  'home': 'Home',
  'games': 'Games',
  'rewards': 'Rewards',
  'shop': 'Shop',
  'profile': 'Profile',
  'play': 'Play now',
  'daily': 'Today’s Brain Challenge',
  'quick': 'Quick play',
  'continue': 'Continue playing',
  'missions': 'Daily missions',
  'streak': 'Streak',
  'level': 'Level',
  'coins': 'Coins',
  'diamonds': 'Diamonds',
  'search': 'Search games',
  'all': 'All games',
  'favorites': 'Favorites',
  'recent': 'Recent',
  'categories': 'Categories',
  'best': 'Personal best',
  'difficulty': 'Difficulty',
  'mode': 'Mode',
  'start': 'Start game',
  'score': 'Score',
  'pause': 'Pause',
  'resume': 'Resume',
  'hint': 'Hint',
  'quit': 'Quit game',
  'result': 'Great thinking!',
  'replay': 'Replay',
  'next': 'Next game',
  'earned': 'Earned',
  'daily_login': 'Daily login',
  'claim': 'Claim reward',
  'achievements': 'Achievements',
  'inventory': 'Inventory',
  'statistics': 'Statistics',
  'settings': 'Settings',
  'language': 'Language',
  'appearance': 'Appearance',
  'accessibility': 'Accessibility',
  'sound': 'Sound',
  'haptics': 'Haptics',
  'reduce_motion': 'Reduce motion',
  'reduce_effects': 'Reduce effects',
  'large_text': 'Large text',
  'high_contrast': 'High contrast',
  'offline': 'Works offline',
  'save': 'Save your progress',
  'google': 'Sign in with Google',
  'later': 'Available in a future update',
  'welcome': 'Play • Think • Compete • Collect',
  'choose_language': 'Choose your language',
  'choose_character': 'Choose your first character',
  'get_started': 'Start playing',
  'not_enough': 'Not enough currency',
  'owned': 'Owned',
  'equip': 'Equip',
  'equipped': 'Equipped',
  'buy': 'Buy',
  'watch': 'Watch & earn',
  'ad_unavailable': 'Ads need an internet connection and will be added later.',
};

// Complete navigation and first-run vocabulary for every initial locale. Other
// keys fall back to English until reviewed translations are added to the pack.
const _nav = <String, List<String>>{
  'fa': [
    'خانه',
    'بازی‌ها',
    'جایزه‌ها',
    'فروشگاه',
    'پروفایل',
    'بازی کن',
    'انتخاب زبان',
    'شخصیت اولت را انتخاب کن',
    'شروع بازی',
  ],
  'ps': [
    'کور',
    'لوبې',
    'جایزې',
    'پلورنځی',
    'پروفایل',
    'لوبه پیل کړه',
    'ژبه وټاکئ',
    'خپل لومړی کرکټر وټاکئ',
    'لوبه پیل کړه',
  ],
  'ar': [
    'الرئيسية',
    'الألعاب',
    'المكافآت',
    'المتجر',
    'الملف الشخصي',
    'العب الآن',
    'اختر لغتك',
    'اختر شخصيتك الأولى',
    'ابدأ اللعب',
  ],
  'ur': [
    'ہوم',
    'گیمز',
    'انعامات',
    'اسٹور',
    'پروفائل',
    'ابھی کھیلیں',
    'زبان منتخب کریں',
    'اپنا پہلا کردار چنیں',
    'کھیلنا شروع کریں',
  ],
  'es': [
    'Inicio',
    'Juegos',
    'Recompensas',
    'Tienda',
    'Perfil',
    'Jugar',
    'Elige tu idioma',
    'Elige tu personaje',
    'Empezar a jugar',
  ],
  'pt': [
    'Início',
    'Jogos',
    'Recompensas',
    'Loja',
    'Perfil',
    'Jogar',
    'Escolha o idioma',
    'Escolha seu personagem',
    'Começar',
  ],
  'fr': [
    'Accueil',
    'Jeux',
    'Récompenses',
    'Boutique',
    'Profil',
    'Jouer',
    'Choisissez votre langue',
    'Choisissez votre personnage',
    'Commencer',
  ],
  'de': [
    'Start',
    'Spiele',
    'Belohnungen',
    'Shop',
    'Profil',
    'Jetzt spielen',
    'Sprache wählen',
    'Figur wählen',
    'Losspielen',
  ],
  'it': [
    'Home',
    'Giochi',
    'Premi',
    'Negozio',
    'Profilo',
    'Gioca',
    'Scegli la lingua',
    'Scegli il personaggio',
    'Inizia',
  ],
  'nl': [
    'Home',
    'Spellen',
    'Beloningen',
    'Winkel',
    'Profiel',
    'Spelen',
    'Kies je taal',
    'Kies je personage',
    'Beginnen',
  ],
  'tr': [
    'Ana sayfa',
    'Oyunlar',
    'Ödüller',
    'Mağaza',
    'Profil',
    'Oyna',
    'Dilini seç',
    'İlk karakterini seç',
    'Oynamaya başla',
  ],
  'ru': [
    'Главная',
    'Игры',
    'Награды',
    'Магазин',
    'Профиль',
    'Играть',
    'Выберите язык',
    'Выберите героя',
    'Начать игру',
  ],
  'pl': [
    'Start',
    'Gry',
    'Nagrody',
    'Sklep',
    'Profil',
    'Graj',
    'Wybierz język',
    'Wybierz postać',
    'Zacznij grać',
  ],
  'id': [
    'Beranda',
    'Game',
    'Hadiah',
    'Toko',
    'Profil',
    'Main',
    'Pilih bahasa',
    'Pilih karakter',
    'Mulai bermain',
  ],
  'vi': [
    'Trang chủ',
    'Trò chơi',
    'Phần thưởng',
    'Cửa hàng',
    'Hồ sơ',
    'Chơi ngay',
    'Chọn ngôn ngữ',
    'Chọn nhân vật',
    'Bắt đầu',
  ],
  'hi': [
    'होम',
    'खेल',
    'इनाम',
    'दुकान',
    'प्रोफ़ाइल',
    'खेलें',
    'भाषा चुनें',
    'पहला पात्र चुनें',
    'खेल शुरू करें',
  ],
  'bn': [
    'হোম',
    'গেম',
    'পুরস্কার',
    'দোকান',
    'প্রোফাইল',
    'খেলুন',
    'ভাষা বেছে নিন',
    'চরিত্র বেছে নিন',
    'খেলা শুরু করুন',
  ],
  'ja': [
    'ホーム',
    'ゲーム',
    '報酬',
    'ショップ',
    'プロフィール',
    'プレイ',
    '言語を選択',
    'キャラクターを選択',
    'プレイ開始',
  ],
  'ko': ['홈', '게임', '보상', '상점', '프로필', '플레이', '언어 선택', '캐릭터 선택', '시작하기'],
  'zh': ['首页', '游戏', '奖励', '商店', '个人资料', '开始游戏', '选择语言', '选择角色', '开始'],
};
const _navKeys = [
  'home',
  'games',
  'rewards',
  'shop',
  'profile',
  'play',
  'choose_language',
  'choose_character',
  'get_started',
];

// Asset maps are decoded once per locale; missing keys fall back to English.
// UI callers can keep using the existing synchronous tr(language, key) API.
final Map<String, Map<String, String>> _jsonCache = {};
Future<void> loadLanguage(String language) async {
  if (!_jsonCache.containsKey('en')) await _loadJson('en');
  if (!_jsonCache.containsKey(language)) await _loadJson(language);
}
Future<void> _loadJson(String language) async {
  try {
    final raw = await rootBundle.loadString('assets/lang/$language.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final flattened = <String, String>{};
    void flatten(Map<String, dynamic> source, String prefix) {
      for (final entry in source.entries) {
        final path = prefix.isEmpty ? entry.key : '$prefix.${entry.key}';
        if (entry.value is Map<String, dynamic>) {
          flatten(entry.value as Map<String, dynamic>, path);
        } else if (entry.value is String) {
          flattened[path] = entry.value as String;
        }
      }
    }
    flatten(decoded, '');
    _jsonCache[language] = flattened;
  } catch (_) {
    _jsonCache[language] = {};
  }
}
String tr(String language, String key, [Map<String, String> params = const {}]) {
  final jsonValue = _jsonCache[language]?[key] ?? _jsonCache['en']?[key];
  if (jsonValue != null) return _interpolate(jsonValue, params);
  final values = _nav[language];
  final index = _navKeys.indexOf(key);
  if (values != null && index >= 0) return values[index];
  return _interpolate(_english[key] ?? key, params);
}

String _interpolate(String value, Map<String, String> params) {
  if (params.isEmpty) return value;
  return value.replaceAllMapped(RegExp(r'\{([a-zA-Z_]+)\}'),
    (match) => params[match.group(1)] ?? match.group(0)!);
}
