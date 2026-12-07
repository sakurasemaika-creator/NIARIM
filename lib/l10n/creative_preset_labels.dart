import '../models/layer.dart';
import 'app_localizations.dart';

String editingLayerLabel(AppLocalizations words, Layer layer) =>
    layer.localizedStarterName
    ? words.layerPanelDefaultLayerName(1)
    : layer.name;

/// These are display names. Saved names remain the input to the procedural
/// texture engine and keep their meaning when a project changes hands.
String creativePresetLabel(
  AppLocalizations words,
  String savedName, {
  required bool builtIn,
}) {
  if (!builtIn) return savedName;
  final locale = words.localeName;
  final language = locale.startsWith('zh_Hant')
      ? 'zh_Hant'
      : locale.split('_').first;
  final languageIndex = _languages.indexOf(language);
  if (languageIndex < 0) return savedName;

  String? translate(String name) => _labels[name]?[languageIndex];
  final exact = translate(savedName);
  if (exact != null) return exact;

  final percentage = _percentage.firstMatch(savedName);
  if (percentage != null) {
    final label = translate(percentage[1]!);
    if (label != null) return '$label ${percentage[2]}%';
  }
  final denier = _denier.firstMatch(savedName);
  if (denier != null) {
    final count = int.parse(denier[2]!);
    return '${_hosieryName(languageIndex, count)} ${denier[2]}D';
  }
  final dither = _dither.firstMatch(savedName);
  if (dither != null) {
    return '${translate('ピクセルディザ')} (${dither[1]}, ${dither[2]}%)';
  }
  return savedName;
}

const _languages = ['en', 'es', 'fr', 'ko', 'zh', 'zh_Hant'];
final _percentage = RegExp(r'^(網点|ピクセル砂目) (\d+)%$');
final _denier = RegExp(r'^(ストッキング|タイツ) (\d+)デニール$');

/// ストッキング・タイツのトーンの、[_languages]の言語での名前。どのデニールから
/// 呼び名が変わるかは、それぞれの国の呼び方に合わせる（所有者の判断、
/// 2026-11-28）。日本語は保存した名前（30デニール未満がストッキング、30以上が
/// タイツ）をそのまま出す。
String _hosieryName(int language, int denier) {
  final names = _hosieryNames[language];
  var name = names.first.$2;
  for (final (from, word) in names) {
    if (denier >= from) name = word;
  }
  return name;
}

/// 言語ごとの（このデニールから, 呼び名）。
const _hosieryNames = <List<(int, String)>>[
  // en（アメリカ）: sheer styles are pantyhose, opaque ones from 40 denier
  // are tights. https://en.wikipedia.org/wiki/Tights (American English),
  // https://www.bustle.com/style/best-sheer-black-tights ("over 40 denier is
  // considered opaque"), Macy's HUE opaque tights at 40 denier.
  [(0, 'Pantyhose'), (40, 'Tights')],
  // es（スペイン）: Falke ES "hasta 30 deniers, las mallas son transparentes; a
  // partir de 40 deniers … más gruesas y opacas"
  // (https://www.falke.com/es_es/mujer/medias-calcetines/pantis-leggings);
  // Zalando ES and El Corte Inglés sell 40 denier as medias opacas.
  [(0, 'Medias'), (40, 'Medias opacas')],
  // fr: collant voile up to 20 deniers, semi-opaque from 25, opaque from
  // 45–50 (https://vvanat.fr/blog/collant-voile-transparent/; La Redoute
  // sells « collant voile 20 deniers » and « collant opaque 50 deniers »).
  // « Bas » are stay-ups, so every name says « collant ».
  [(0, 'Collant voile'), (25, 'Collant semi-opaque'), (50, 'Collant opaque')],
  // ko: 스타킹, and 타이츠 from 50 denier (나무위키 「타이츠」: 여러 업체에서
  // 50 데니어 이상이면 타이츠로 분류, https://namu.wiki/w/타이츠; 다이소 sells
  // 40D as 압박스타킹). The spelling follows the 외래어 표기법 (타이츠).
  [(0, '스타킹'), (50, '타이츠')],
  // zh: 8–15D 超薄、20–40D 薄款丝袜、50–80D 微透、100D+ 不透
  // (https://m.maigoo.com/goomai/173094.html); from 50D the thicker ones are
  // sold as 打底袜.
  [(0, '丝袜'), (50, '打底袜')],
  // zh_Hant（台灣）: 「絲襪」的丹尼數小於30，30丹以上為褲襪
  // (https://www.popdaily.com.tw/article/21972,
  // https://look.s3.com.tw/look/beauty/water/page/10442).
  [(0, '絲襪'), (30, '褲襪')],
];
final _dither = RegExp(r'^ピクセルディザ（[^・]+・(\d+×\d+)・(\d+)%）$');

const _labels = <String, List<String>>{
  "ペン": ["Pen", "Pluma", "Plume", "펜", "钢笔", "鋼筆"],
  "Gペン": ["G pen", "Plumilla G", "Plume G", "G펜", "G笔", "G筆"],
  "エアブラシ": ["Airbrush", "Aerógrafo", "Aérosol", "에어브러시", "喷枪", "噴槍"],
  "混色ブラシ": [
    "Mixing brush",
    "Pincel mezclador",
    "Pinceau mélangeur",
    "혼색 브러시",
    "混色笔刷",
    "混色筆刷",
  ],
  "マーカーペン": ["Marker", "Rotulador", "Marqueur", "마커", "马克笔", "麥克筆"],
  "カリグラフィー": ["Calligraphy", "Caligrafía", "Calligraphie", "캘리그래피", "书法", "書法"],
  "鉛筆": ["Pencil", "Lápiz", "Crayon", "연필", "铅笔", "鉛筆"],
  "丸ペン": ["Round nib", "Plumilla redonda", "Plume ronde", "둥근 펜", "圆笔", "圓筆"],
  "平筆": ["Flat brush", "Pincel plano", "Pinceau plat", "평붓", "平头笔刷", "平頭筆刷"],
  "油彩筆": [
    "Oil brush",
    "Pincel al óleo",
    "Pinceau à l’huile",
    "유화 붓",
    "油画笔",
    "油畫筆",
  ],
  "かすれ筆": ["Dry brush", "Pincel seco", "Pinceau sec", "마른 붓", "干笔", "乾筆"],
  "ペインティングナイフ": [
    "Palette knife",
    "Espátula",
    "Couteau à peindre",
    "페인팅 나이프",
    "油画厚涂",
    "油畫厚塗",
  ],
  "水彩": ["Watercolour", "Acuarela", "Aquarelle", "수채화", "水彩", "水彩"],
  "ぼかし": ["Blur", "Desenfoque", "Flou", "흐림", "模糊", "模糊"],
  "チョーク": ["Chalk", "Tiza", "Craie", "분필", "粉笔", "粉筆"],
  "ピクセルペン": [
    "Pixel pen",
    "Lápiz de píxeles",
    "Plume pixel",
    "픽셀 펜",
    "像素笔",
    "像素筆",
  ],
  "面相筆": [
    "Detail brush",
    "Pincel de detalle",
    "Pinceau de détail",
    "세필",
    "细节笔刷",
    "細節筆刷",
  ],
  "グリッターペン": [
    "Glitter pen",
    "Pluma de purpurina",
    "Stylo à paillettes",
    "글리터 펜",
    "闪粉笔",
    "閃粉筆",
  ],
  "ラメペン": [
    "Shimmer pen",
    "Pluma brillante",
    "Stylo scintillant",
    "반짝이 펜",
    "珠光笔",
    "珠光筆",
  ],
  "チェーン（太）": [
    "Chain (thick)",
    "Cadena gruesa",
    "Chaîne épaisse",
    "체인 (굵게)",
    "链条（粗）",
    "鍊條（粗）",
  ],
  "チェーン（中）": [
    "Chain (medium)",
    "Cadena mediana",
    "Chaîne moyenne",
    "체인 (보통)",
    "链条（中）",
    "鍊條（中）",
  ],
  "チェーン（細）": [
    "Chain (thin)",
    "Cadena fina",
    "Chaîne fine",
    "체인 (가늘게)",
    "链条（细）",
    "鍊條（細）",
  ],
  "ボールチェーン": [
    "Ball chain",
    "Cadena de bolas",
    "Chaînette à billes",
    "볼 체인",
    "珠链",
    "珠鍊",
  ],
  "ネット": ["Net", "Red", "Filet", "그물", "网", "網"],
  "ウェーブヘア（俯瞰）": [
    "Wavy hair (high angle)",
    "Pelo ondulado (picado)",
    "Cheveux ondulés (plongée)",
    "웨이브 헤어 (위에서)",
    "波浪发（俯视）",
    "波浪髮（俯視）",
  ],
  "前髪": ["Bangs", "Flequillo", "Frange", "앞머리", "刘海", "瀏海"],
  "四コマ漫画": [
    "Four-panel comic",
    "Cómic de cuatro viñetas",
    "BD à quatre cases",
    "네 컷 만화",
    "四格漫画",
    "四格漫畫",
  ],
  "木炭（粗目）": [
    "Charcoal (coarse)",
    "Carboncillo grueso",
    "Fusain à gros grain",
    "목탄 (굵은 결)",
    "炭笔（粗纹）",
    "炭筆（粗紋）",
  ],
  "ガッシュ（不透明水彩）": ["Gouache", "Gouache", "Gouache", "과슈", "水粉", "水粉"],
  "鉛筆（4B）": [
    "Pencil (4B)",
    "Lápiz (4B)",
    "Crayon (4B)",
    "연필 (4B)",
    "铅笔（4B）",
    "鉛筆（4B）",
  ],
  "パステル（粉）": [
    "Soft pastel",
    "Pastel blando",
    "Pastel tendre",
    "소프트 파스텔",
    "软粉彩",
    "軟粉彩",
  ],
  "雲": ["Cloud", "Nube", "Nuage", "구름", "云", "雲"],
  "右巻きヘア": [
    "Hair curl (right)",
    "Rizo a la derecha",
    "Boucle à droite",
    "오른쪽 컬",
    "右卷发",
    "右捲髮",
  ],
  "左巻きヘア": [
    "Hair curl (left)",
    "Rizo a la izquierda",
    "Boucle à gauche",
    "왼쪽 컬",
    "左卷发",
    "左捲髮",
  ],
  "ウェーブヘア（煽り）": [
    "Wavy hair (low angle)",
    "Pelo ondulado (contrapicado)",
    "Cheveux ondulés (contre-plongée)",
    "웨이브 헤어 (아래에서)",
    "波浪发（仰视）",
    "波浪髮（仰視）",
  ],
  "三日月カールヘア": [
    "Crescent hair curl",
    "Rizo de media luna",
    "Boucle en croissant",
    "초승달 컬",
    "月牙卷发",
    "月牙捲髮",
  ],
  "リボン（ウェーブ俯瞰）": [
    "Wavy ribbon (high angle)",
    "Cinta ondulada (picado)",
    "Ruban ondulé (plongée)",
    "웨이브 리본 (위에서)",
    "波浪丝带（俯视）",
    "波浪緞帶（俯視）",
  ],
  "リボン（ウェーブ煽り）": [
    "Wavy ribbon (low angle)",
    "Cinta ondulada (contrapicado)",
    "Ruban ondulé (contre-plongée)",
    "웨이브 리본 (아래에서)",
    "波浪丝带（仰视）",
    "波浪緞帶（仰視）",
  ],
  "リボン（右巻き）": [
    "Ribbon curl (right)",
    "Cinta rizada a la derecha",
    "Ruban bouclé à droite",
    "리본 (오른쪽 컬)",
    "丝带（右卷）",
    "緞帶（右捲）",
  ],
  "リボン（左巻き）": [
    "Ribbon curl (left)",
    "Cinta rizada a la izquierda",
    "Ruban bouclé à gauche",
    "리본 (왼쪽 컬)",
    "丝带（左卷）",
    "緞帶（左捲）",
  ],
  "リボン（三日月カール）": [
    "Crescent ribbon curl",
    "Cinta rizada en media luna",
    "Ruban bouclé en croissant",
    "리본 (초승달 컬)",
    "丝带（月牙卷）",
    "緞帶（月牙捲）",
  ],
  "雲（ベタ塗り）": [
    "Cloud (solid)",
    "Nube rellena",
    "Nuage plein",
    "구름 (단색)",
    "云（实心）",
    "雲（實心）",
  ],
  "三角形": ["Triangle", "Triángulo", "Triangle", "삼각형", "三角形", "三角形"],
  "五角形": ["Pentagon", "Pentágono", "Pentagone", "오각형", "五边形", "五邊形"],
  "六角形": ["Hexagon", "Hexágono", "Hexagone", "육각형", "六边形", "六邊形"],
  "星": ["Star", "Estrella", "Étoile", "별", "星形", "星形"],
  "ハート": ["Heart", "Corazón", "Cœur", "하트", "心形", "心形"],
  "吹き出し": [
    "Speech bubble",
    "Bocadillo",
    "Bulle de dialogue",
    "말풍선",
    "对话气泡",
    "對話泡泡",
  ],
  "矢印": ["Arrow", "Flecha", "Flèche", "화살표", "箭头", "箭頭"],
  "円": ["Circle", "Círculo", "Cercle", "원", "圆形", "圓形"],
  "四角形": ["Square", "Cuadrado", "Carré", "사각형", "方形", "方形"],
  "丸角四角": [
    "Rounded square",
    "Cuadrado redondeado",
    "Carré arrondi",
    "둥근 사각형",
    "圆角方形",
    "圓角方形",
  ],
  "菱形": ["Diamond", "Rombo", "Losange", "마름모", "菱形", "菱形"],
  "八角形": ["Octagon", "Octágono", "Octogone", "팔각형", "八边形", "八邊形"],
  "ドーナツ": ["Ring", "Anillo", "Anneau", "고리", "圆环", "圓環"],
  "四芒星": [
    "Four-point star",
    "Estrella de cuatro puntas",
    "Étoile à quatre branches",
    "네 갈래 별",
    "四角星",
    "四角星",
  ],
  "キラキラ": ["Sparkles", "Destellos", "Scintillements", "반짝임", "闪光", "閃光"],
  "しずく": ["Drop", "Gota", "Goutte", "물방울", "水滴", "水滴"],
  "青筋マーク": [
    "Anger mark",
    "Marca de enfado",
    "Symbole de colère",
    "분노 마크",
    "青筋符号",
    "青筋符號",
  ],
  "音符": ["Music note", "Nota musical", "Note de musique", "음표", "音符", "音符"],
  "スノーフレーク": [
    "Snowflake",
    "Copo de nieve",
    "Flocon de neige",
    "눈 결정",
    "六角结晶",
    "六角結晶",
  ],
  "花びら": ["Petals", "Pétalos", "Pétales", "꽃잎", "落花", "落花"],
  "稲妻": ["Lightning", "Relámpago", "Éclair", "번개", "闪电", "閃電"],
  "花": ["Flower", "Flor", "Fleur", "꽃", "花朵", "花朵"],
  "チェックマーク": [
    "Checkmark",
    "Marca de verificación",
    "Coche",
    "체크 표시",
    "勾号",
    "勾號",
  ],
  "両矢印": [
    "Double-headed arrow",
    "Flecha de dos puntas",
    "Flèche à deux pointes",
    "양방향 화살표",
    "双向箭头",
    "雙向箭頭",
  ],
  "葉っぱ": ["Leaves", "Hojas", "Feuilles", "잎", "叶片", "葉片"],
  "草": ["Grass", "Hierba", "Herbe", "풀", "草", "草"],
  "葉っぱ（ベタ塗り）": [
    "Leaves (solid)",
    "Hojas rellenas",
    "Feuilles pleines",
    "잎 (단색)",
    "叶片（实心）",
    "葉片（實心）",
  ],
  "草（ベタ塗り）": [
    "Grass (solid)",
    "Hierba rellena",
    "Herbe pleine",
    "풀 (단색)",
    "草（实心）",
    "草（實心）",
  ],
  "ライン 細": ["Fine lines", "Líneas finas", "Lignes fines", "가는 선", "细线", "細線"],
  "ライン 太": [
    "Thick lines",
    "Líneas gruesas",
    "Lignes épaisses",
    "굵은 선",
    "粗线",
    "粗線",
  ],
  "ライン 縦細": [
    "Fine vertical lines",
    "Líneas verticales finas",
    "Lignes verticales fines",
    "가는 세로선",
    "细竖线",
    "細直線",
  ],
  "ライン 縦太": [
    "Thick vertical lines",
    "Líneas verticales gruesas",
    "Lignes verticales épaisses",
    "굵은 세로선",
    "粗竖线",
    "粗直線",
  ],
  "ライン 斜め細": [
    "Fine diagonal lines",
    "Líneas diagonales finas",
    "Lignes diagonales fines",
    "가는 사선",
    "细斜线",
    "細斜線",
  ],
  "ライン 斜め太": [
    "Thick diagonal lines",
    "Líneas diagonales gruesas",
    "Lignes diagonales épaisses",
    "굵은 사선",
    "粗斜线",
    "粗斜線",
  ],
  "クロスハッチ 細": [
    "Fine crosshatch",
    "Tramado cruzado fino",
    "Hachures croisées fines",
    "가는 교차선",
    "细交叉排线",
    "細交叉排線",
  ],
  "クロスハッチ 中": [
    "Medium crosshatch",
    "Tramado cruzado medio",
    "Hachures croisées moyennes",
    "중간 교차선",
    "中等交叉排线",
    "中等交叉排線",
  ],
  "クロスハッチ 太": [
    "Thick crosshatch",
    "Tramado cruzado grueso",
    "Hachures croisées épaisses",
    "굵은 교차선",
    "粗交叉排线",
    "粗交叉排線",
  ],
  "クロスハッチ 斜め細": [
    "Fine diagonal crosshatch",
    "Tramado diagonal fino",
    "Hachures diagonales fines",
    "가는 사선 격자",
    "细斜向排线",
    "細斜向排線",
  ],
  "クロスハッチ 斜め太": [
    "Thick diagonal crosshatch",
    "Tramado diagonal grueso",
    "Hachures diagonales épaisses",
    "굵은 사선 격자",
    "粗斜向排线",
    "粗斜向排線",
  ],
  "砂目 細": ["Fine grain", "Grano fino", "Grain fin", "가는 입자", "细砂纹", "細砂紋"],
  "砂目 中": ["Medium grain", "Grano medio", "Grain moyen", "중간 입자", "中砂纹", "中砂紋"],
  "砂目 粗": ["Coarse grain", "Grano grueso", "Gros grain", "굵은 입자", "粗砂纹", "粗砂紋"],
  "同心円": [
    "Concentric circles",
    "Círculos concéntricos",
    "Cercles concentriques",
    "동심원",
    "同心圆",
    "同心圓",
  ],
  "波線": [
    "Wavy lines",
    "Líneas onduladas",
    "Lignes ondulées",
    "물결선",
    "波浪线",
    "波浪線",
  ],
  "レンガ": ["Brick", "Ladrillo", "Brique", "벽돌", "砖纹", "磚紋"],
  "水彩紙": [
    "Watercolour paper",
    "Papel de acuarela",
    "Papier aquarelle",
    "수채화 용지",
    "水彩纸",
    "水彩紙",
  ],
  "画用紙": [
    "Drawing paper",
    "Papel de dibujo",
    "Papier à dessin",
    "도화지",
    "图画纸",
    "圖畫紙",
  ],
  "キャンバス地": ["Canvas", "Lienzo", "Toile", "캔버스 천", "画布纹", "畫布紋"],
  "青海波": [
    "Seigaiha waves",
    "Olas seigaiha",
    "Vagues seigaiha",
    "청해파 무늬",
    "青海波",
    "青海波",
  ],
  "麻の葉": [
    "Hemp leaf (asanoha)",
    "Hoja de cáñamo (asanoha)",
    "Feuille de chanvre (asanoha)",
    "삼잎 무늬",
    "麻叶纹",
    "麻葉紋",
  ],
  "輪つなぎ": [
    "Interlocking rings (shippo)",
    "Anillos entrelazados (shippo)",
    "Anneaux entrelacés (shippo)",
    "칠보 무늬",
    "连环纹",
    "連環紋",
  ],
  "うろこ": [
    "Scales (uroko)",
    "Escamas (uroko)",
    "Écailles (uroko)",
    "비늘 무늬",
    "三角纹",
    "三角紋",
  ],
  "チェック柄": ["Gingham", "Cuadros vichy", "Vichy", "체크 무늬", "格子布纹", "格子布紋"],
  "ハウンドトゥース": [
    "Houndstooth",
    "Pata de gallo",
    "Pied-de-poule",
    "하운드투스",
    "锯齿格纹",
    "鋸齒格紋",
  ],
  "方眼 細": [
    "Fine grid",
    "Cuadrícula fina",
    "Grille fine",
    "가는 격자",
    "细方格",
    "細方格",
  ],
  "方眼 太": [
    "Thick grid",
    "Cuadrícula gruesa",
    "Grille épaisse",
    "굵은 격자",
    "粗方格",
    "粗方格",
  ],
  "ピクセル市松（1px）": [
    "Pixel checkerboard (1 px)",
    "Damero de píxeles (1 px)",
    "Damier pixel (1 px)",
    "픽셀 체커보드 (1px)",
    "像素棋盘（1px）",
    "像素棋盤（1px）",
  ],
  "ピクセル格子（1px）": [
    "Pixel grid (1 px)",
    "Cuadrícula de píxeles (1 px)",
    "Grille pixel (1 px)",
    "픽셀 격자 (1px)",
    "像素网格（1px）",
    "像素網格（1px）",
  ],
  "ピクセル斜め格子（1px）": [
    "Diagonal pixel grid (1 px)",
    "Cuadrícula diagonal (1 px)",
    "Grille pixel oblique (1 px)",
    "픽셀 사선 격자 (1px)",
    "斜向像素网格（1px）",
    "斜向像素網格（1px）",
  ],
  "ピクセル散らし（1px）": [
    "Pixel scatter (1 px)",
    "Píxeles dispersos (1 px)",
    "Pixels dispersés (1 px)",
    "흩어진 픽셀 (1px)",
    "散点像素（1px）",
    "散點像素（1px）",
  ],
  "ピクセルボーダー（横1px）": [
    "Horizontal pixel stripes (1 px)",
    "Rayas horizontales (1 px)",
    "Rayures horizontales (1 px)",
    "픽셀 가로줄 (1px)",
    "横向像素条纹（1px）",
    "橫向像素條紋（1px）",
  ],
  "ピクセルストライプ（縦1px）": [
    "Vertical pixel stripes (1 px)",
    "Rayas verticales (1 px)",
    "Rayures verticales (1 px)",
    "픽셀 세로줄 (1px)",
    "竖向像素条纹（1px）",
    "直向像素條紋（1px）",
  ],
  "ピクセル斜め縞（1px）": [
    "Diagonal pixel stripes (1 px)",
    "Rayas diagonales (1 px)",
    "Rayures diagonales (1 px)",
    "픽셀 사선 줄무늬 (1px)",
    "斜向像素条纹（1px）",
    "斜向像素條紋（1px）",
  ],
  "ピクセルレンガ": [
    "Pixel brick",
    "Ladrillo de píxeles",
    "Brique pixel",
    "픽셀 벽돌",
    "像素砖纹",
    "像素磚紋",
  ],
  "網点": [
    "Halftone dots",
    "Puntos de semitono",
    "Points de demi-teinte",
    "망점",
    "网点",
    "網點",
  ],
  "ピクセル砂目": [
    "Pixel grain",
    "Grano de píxeles",
    "Grain pixel",
    "픽셀 입자",
    "像素砂纹",
    "像素砂紋",
  ],
  "ピクセルディザ": [
    "Pixel dither",
    "Tramado de píxeles",
    "Trame pixel",
    "픽셀 디더",
    "像素抖动",
    "像素抖動",
  ],
};
