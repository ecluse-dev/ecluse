/// Prénoms d'autres langues que la table de l'Insee ne retient pas (P2-1513,
/// décision 359 du mainteneur).
///
/// Pourquoi : le fichier des prénoms ne compte que les naissances en France ;
/// un prénom porté par moins de 20 d'entre elles partait en clair avec son
/// nom (mesure P2-1323 : surtout vietnamiens, chinois, africains).
///
/// Liste **écrite par le projet** (`agent/specs/P2-1323-candidats.json.txt`),
/// réduite aux prénoms sous le seuil 20 : aucune source tierce, aucun fichier
/// de personnes. Sont écartées les formes qui, sans accents, s'écrivent aussi
/// en français courant (« LE », « TU », « AN », « VU », « SANG », « LIEN »,
/// « CHIEN », « NU », « TRAM », « TRUC », « MIN », « HA », « BO », « MY ») ou
/// ouvrent un nom d'activité (« Qi gong », « Feng shui », « Ping-pong »). Ce
/// tri a été fait à la lecture, sans méthode exhaustive.
///
/// Elle n'est ni complète ni équilibrée entre les langues (`LIMITES.md`).
///
/// Formes normalisées par `normName` : capitales, sans accents.
library;

/// Les prénoms, sous la forme que rend `normName`.
const Set<String> prenomsAutresLangues = {
  // Afrique subsaharienne.
  'KOFI', 'KWABENA', 'EMEKA', 'CHIDI', 'CHINEDU', 'OBINNA', 'IKECHUKWU', //
  'OLUWASEUN', 'BABATUNDE', 'AYODELE', 'TUNDE', 'KODJO', 'KOMLAN', //
  'MAWULI', 'AFFOUE', 'ADJOUA', 'AMENAN', 'AHOU', 'ABENA', 'AKOSUA', //
  'EFUA', 'CHIAMAKA', 'NGOZI', 'ADAEZE', 'FUNMILAYO', 'YEWANDE', 'FOLAKE', //
  'AKOUVI', //
  // Turc.
  'BERK', //
  // Vietnamien.
  'KHANG', 'PHUC', 'DUNG', 'QUAN', 'HIEU', 'KHOA', 'DAT', 'KIEN', 'TUNG', //
  'CUONG', 'THANG', 'BINH', 'LOC', 'NGHIA', 'NHAN', 'THINH', //
  'DIEP', 'GIANG', 'HIEP', 'HOA', 'KHAI', 'KHIEM', 'MANH', 'PHAT', //
  'PHU', 'THUAN', 'TIN', 'TRUONG', 'UY', 'CHAU', 'CUC', 'DIEM', //
  'DIU', 'DIEU', 'DUYEN', 'HAN', 'HANG', 'HANH', 'HIEN', 'HUE', 'HUONG', //
  'HUYEN', 'KIEU', 'LY', 'NGA', 'NGAN', 'NGUYET', 'NHI', //
  'NHUNG', 'OANH', 'QUYEN', 'SUONG', 'THAM', 'TRANG', //
  'TRINH', 'TUYET', 'UYEN', 'VY', 'YEN', 'THOA', 'NGOAN', //
  // Chinois (pinyin).
  'WEI', 'FANG', 'NA', 'JING', 'LI', 'QIANG', 'LEI', 'YANG', 'YONG', //
  'JIE', 'MING', 'CHAO', 'XIUYING', 'XIA', 'GANG', 'GUIYING', //
  'HUI', 'XIN', 'FEI', 'YING', 'HUA', 'LING', 'QING', 'PENG', //
  'YU', 'BIN', 'LIANG', 'XIANG', 'DONG', 'NAN', 'NING', 'TING', 'XIAO', //
  'XUE', 'YI', 'ZE', 'ZHEN', 'ZHI', 'ZIHAN', 'ZIXUAN', 'YUXUAN', 'HAORAN', //
  'HAOYU', 'YICHEN', 'YUCHEN', 'ZIMO', 'MUCHEN', 'XINYI', 'XINYU', //
  'YUTONG', 'KEXIN', 'MENGYAO', 'MENGQI', 'YUHAN', 'SHIHAN', 'JIAYI', //
  'JIAHUI', 'JIAQI', 'YUXIN', 'RUOXI', 'YINUO', 'ZIHAO', 'JUNJIE', //
  'HAOTIAN', 'TIANYU', 'JIAHAO', 'MINGZE', 'YIFAN', 'WENJUN', 'JIANGUO', //
  'JIANHUA', 'ZHIQIANG', 'XIAOMING', 'XIAOHONG', 'XIAOYAN', 'XIAOLI', //
  'XIAOMEI', 'TINGTING', 'DANDAN', 'JINGJING', 'FANGFANG', 'YANYAN', //
  'MEILING', 'MEIHUA', 'SHUFEN', 'SHUZHEN', 'YUZHEN', 'YULAN', 'QIUYUE', //
  'WENHUI', 'ZHIWEI', 'WEIWEI', 'YING ER', 'SHAOHUA', 'ZHONG', 'WEN', //
  //
  // Europe de l'Est.
  'ANDRZEJ', 'KRZYSZTOF', 'MARCIN', 'GRZEGORZ', 'DMITRI', 'TARAS', //
  'MYKOLA', 'VASYL', 'OLEKSANDR', 'ARBEN', 'MALGORZATA', 'AGNIESZKA', //
  'NADEZHDA', 'HALYNA', 'LARYSA', 'ZUZANA', 'ESZTER', 'ZSOFIA', 'IVETA', //
  'DESISLAVA', 'TEUTA', //
};
