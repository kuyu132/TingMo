import Foundation

enum BuiltInBooks {
  static let all: [Book] = [
    Book(
      id: "hongloumeng",
      title: "红楼梦",
      author: "曹雪芹",
      category: .novel,
      description: "中国古典小说巅峰之作（节选）",
      chapters: [
        Chapter(
          id: "ch1",
          title: "第一回 甄士隐梦幻识通灵 贾雨村风尘怀闺秀",
          content: """
          此开卷第一回也。作者自云：因曾历过一番梦幻之后，故将真事隐去，而借通灵之说，撰此《石头记》一书也。故曰「甄士隐」云云。

          列位看官：你道此书从何而来？说起根由虽近荒唐，细谙则颇有趣味。原来女娲氏炼石补天之时，于大荒山无稽崖炼成高经十二丈、方经二十四丈顽石三万六千五百零一块。
          """
        ),
        Chapter(
          id: "ch2",
          title: "第二回 贾夫人仙逝扬州城 冷子兴演说荣国府",
          content: """
          却说封氏听了，忙与丈夫商议。士隐道：「此事也再无可奈，便依他说便罢了。」遂拿了封皮，与了道人，便欲起身。

          封氏见他如此，只得忍泪吞声，与他别了。士隐随着那僧道飘然而去，竟不知往何方去了。
          """
        ),
      ]
    ),
    Book(
      id: "xiyouji",
      title: "西游记",
      author: "吴承恩",
      category: .novel,
      description: "神魔小说经典（节选）",
      chapters: [
        Chapter(
          id: "ch1",
          title: "第一回 灵根育孕源流出 心性修持大道生",
          content: """
          盖闻天地之数，有十二万九千六百岁为一元。将一元分为十二会，乃子、丑、寅、卯、辰、巳、午、未、申、酉、戌、亥之十二支也。每会该一万八百岁。

          且就一日而论：子时得阳气，而丑则鸡鸣；寅不通光，而卯则日出。
          """
        ),
        Chapter(
          id: "ch2",
          title: "第二回 悟彻菩提真妙理 断魔归本合元神",
          content: """
          话表美猴王得了姓名，怡然踊跃，对菩提前作礼启谢。那祖师即命大众引悟空出二门外，教他洒扫应对，进退周旋之节。

          那猴王去里，又向诸师兄作礼，并师兄深致殷勤。
          """
        ),
      ]
    ),
    Book(
      id: "tangshi",
      title: "唐诗选",
      author: "多位",
      category: .literature,
      description: "名篇按章编排",
      chapters: [
        Chapter(id: "p1", title: "春晓", content: "春眠不觉晓，处处闻啼鸟。\n夜来风雨声，花落知多少。"),
        Chapter(id: "p2", title: "静夜思", content: "床前明月光，疑是地上霜。\n举头望明月，低头思故乡。"),
        Chapter(id: "p3", title: "登鹳雀楼", content: "白日依山尽，黄河入海流。\n欲穷千里目，更上一层楼。"),
      ]
    ),
  ]

  static let builtInIds: Set<String> = Set(all.map(\.id))
}
