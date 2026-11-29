class VocabWord {
  const VocabWord({required this.en, required this.zh});

  final String en;
  final String zh;

  String get firstLetter => en.isEmpty ? '' : en[0].toLowerCase();
}

/// Starter list — expand later without changing TTS wiring.
const List<VocabWord> kStarterWords = [
  VocabWord(en: 'apple', zh: '苹果'),
  VocabWord(en: 'bread', zh: '面包'),
  VocabWord(en: 'cat', zh: '猫'),
  VocabWord(en: 'dog', zh: '狗'),
  VocabWord(en: 'egg', zh: '蛋'),
  VocabWord(en: 'fish', zh: '鱼'),
  VocabWord(en: 'green', zh: '绿色'),
  VocabWord(en: 'house', zh: '房子'),
  VocabWord(en: 'ice', zh: '冰'),
  VocabWord(en: 'juice', zh: '果汁'),
  VocabWord(en: 'king', zh: '国王'),
  VocabWord(en: 'lemon', zh: '柠檬'),
  VocabWord(en: 'moon', zh: '月亮'),
  VocabWord(en: 'night', zh: '夜晚'),
  VocabWord(en: 'orange', zh: '橙子'),
  VocabWord(en: 'pencil', zh: '铅笔'),
  VocabWord(en: 'queen', zh: '女王'),
  VocabWord(en: 'river', zh: '河流'),
  VocabWord(en: 'sun', zh: '太阳'),
  VocabWord(en: 'tree', zh: '树'),
  VocabWord(en: 'umbrella', zh: '雨伞'),
  VocabWord(en: 'violet', zh: '紫罗兰'),
  VocabWord(en: 'water', zh: '水'),
  VocabWord(en: 'yellow', zh: '黄色'),
  VocabWord(en: 'zebra', zh: '斑马'),
];
