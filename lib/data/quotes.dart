// 每日语录：关于语言、阅读、学习与词语本身的英文名句，附中文翻译（自译）。
//
// 来源核实原则：
// - 优先收录能在原著、书信、演讲或 Wikiquote 等可靠来源中查到出处的句子，
//   不凭记忆编造名人名言。
// - 广为流传但查无原始出处、或出处有争议的句子，要么不用，要么标为
//   Anonymous（佚名）。例如常被归于查理大帝的 “second soul” 一句即标佚名；
//   常被归于曼德拉、道格拉斯的流行版本因查无原文，未收录，改用其著作中的原句。
// - 非英语原作（歌德、博尔赫斯、艾柯、孔子、笛卡尔、孟德斯鸠、村上春树、
//   卡尔维诺、加西亚·马尔克斯等）采用通行英译本的措辞。
// - 小说、戏剧、诗歌中的句子，作者记为原作者本人。

class Quote {
  final String text;
  final String translation;
  final String author;
  const Quote(this.text, this.translation, this.author);
}

const List<Quote> kQuotes = [
  Quote(
    'The limits of my language mean the limits of my world.',
    '我的语言的界限，意味着我的世界的界限。',
    'Ludwig Wittgenstein',
  ),
  Quote(
    'Whereof one cannot speak, thereof one must be silent.',
    '对于不能谈论的东西，必须保持沉默。',
    'Ludwig Wittgenstein',
  ),
  Quote(
    'Reading maketh a full man; conference a ready man; and writing an exact man.',
    '读书使人充实，谈话使人机敏，写作使人精确。',
    'Francis Bacon',
  ),
  Quote(
    'Some books are to be tasted, others to be swallowed, and some few to be chewed and digested.',
    '有些书只需浅尝，有些书可以吞读，少数书则要细嚼慢咽、好好消化。',
    'Francis Bacon',
  ),
  Quote(
    "The difference between the almost right word and the right word is really a large matter — 'tis the difference between the lightning-bug and the lightning.",
    '“差不多对的词”和“恰到好处的词”之间，差别其实很大——那是萤火虫和闪电的差别。',
    'Mark Twain',
  ),
  Quote(
    "Classic — a book which people praise and don't read.",
    '经典，就是人人称赞却没人去读的书。',
    'Mark Twain',
  ),
  Quote('Language is the dress of thought.', '语言是思想的衣装。', 'Samuel Johnson'),
  Quote(
    'Every quotation contributes something to the stability or enlargement of the language.',
    '每一条引文，都为语言的稳固或丰富添了一份力。',
    'Samuel Johnson',
  ),
  Quote('Books are the mirrors of the soul.', '书是灵魂的镜子。', 'Virginia Woolf'),
  Quote(
    'Humor is the first of the gifts to perish in a foreign tongue.',
    '幽默感，是在外语中最先凋零的天赋。',
    'Virginia Woolf',
  ),
  Quote(
    'I have always imagined that Paradise will be a kind of library.',
    '我一直想象，天堂大概就是一座图书馆的样子。',
    'Jorge Luis Borges',
  ),
  Quote(
    'Reading is an activity subsequent to writing: more resigned, more civil, more intellectual.',
    '阅读是写作之后的事：更顺从，更文明，也更理智。',
    'Jorge Luis Borges',
  ),
  Quote(
    'He who does not read, at seventy, will have lived only one life: his own. He who reads will have lived five thousand years. Reading is immortality backwards.',
    '不读书的人活到七十岁，只活过自己的一生；读书的人则活过五千年。阅读，是向后延伸的不朽。',
    'Umberto Eco',
  ),
  Quote(
    'Without language, one cannot talk to people and understand them; one cannot share their hopes and aspirations, grasp their history, appreciate their poetry, or savor their songs.',
    '没有语言，就无法与人交谈并理解他们；无法分享他们的希望与抱负，无法把握他们的历史，无法欣赏他们的诗歌，也无法品味他们的歌谣。',
    'Nelson Mandela',
  ),
  Quote(
    'Those who know nothing of foreign languages know nothing of their own.',
    '对外国语言一无所知的人，对自己的语言也一无所知。',
    'Johann Wolfgang von Goethe',
  ),
  Quote('Words, words, words.', '词，词，词。', 'William Shakespeare'),
  Quote('Brevity is the soul of wit.', '简洁是智慧的灵魂。', 'William Shakespeare'),
  Quote(
    'Language is the parent, not the child, of thought.',
    '语言是思想的父母，而非思想的孩子。',
    'Oscar Wilde',
  ),
  Quote(
    'We have really everything in common with America nowadays, except, of course, language.',
    '如今我们和美国什么都一样了——当然，除了语言。',
    'Oscar Wilde',
  ),
  Quote('Language is fossil poetry.', '语言是化石化的诗。', 'Ralph Waldo Emerson'),
  Quote(
    'But if thought corrupts language, language can also corrupt thought.',
    '思想会腐蚀语言，而语言同样能腐蚀思想。',
    'George Orwell',
  ),
  Quote(
    'Never use a long word where a short one will do.',
    '短词能说清的地方，绝不用长词。',
    'George Orwell',
  ),
  Quote(
    "Words can be like X-rays if you use them properly — they'll go through anything.",
    '词语用得得当，就像 X 射线，能穿透一切。',
    'Aldous Huxley',
  ),
  Quote(
    'Learning without thought is labor lost; thought without learning is perilous.',
    '学而不思则罔，思而不学则殆。',
    'Confucius',
  ),
  Quote(
    'The reading of all good books is like a conversation with the finest minds of past centuries.',
    '读一切好书，就像与过去几个世纪最杰出的心灵交谈。',
    'René Descartes',
  ),
  Quote(
    "I have never known any distress that an hour's reading did not relieve.",
    '我从未遇过一种忧愁，是读一小时书不能缓解的。',
    'Montesquieu',
  ),
  Quote('I cannot live without books.', '我不能没有书而活。', 'Thomas Jefferson'),
  Quote(
    'Learning is not attained by chance, it must be sought for with ardor and attended to with diligence.',
    '学问不是碰运气得来的，必须热切地追求、勤勉地钻研。',
    'Abigail Adams',
  ),
  Quote(
    'Reading furnishes the mind only with materials of knowledge; it is thinking that makes what we read ours.',
    '阅读只为心灵提供知识的材料；是思考，让读到的东西真正成为我们自己的。',
    'John Locke',
  ),
  Quote(
    'How many a man has dated a new era in his life from the reading of a book.',
    '多少人的人生新纪元，是从读一本书开始的。',
    'Henry David Thoreau',
  ),
  Quote('Literature is my Utopia.', '文学是我的乌托邦。', 'Helen Keller'),
  Quote(
    'There is no Frigate like a Book to take us Lands away.',
    '没有哪艘帆船，能像一本书那样载我们远行。',
    'Emily Dickinson',
  ),
  Quote(
    'From that moment, I understood the pathway from slavery to freedom.',
    '从那一刻起，我明白了从奴役通往自由的道路。',
    'Frederick Douglass',
  ),
  Quote(
    'The ability to read awoke inside me some long dormant craving to be mentally alive.',
    '阅读的能力，唤醒了我心中某种沉睡已久的渴望——渴望在精神上活过来。',
    'Malcolm X',
  ),
  Quote(
    'There is no greater agony than bearing an untold story inside you.',
    '没有什么痛苦，比把一个没讲出来的故事憋在心里更难熬。',
    'Maya Angelou',
  ),
  Quote(
    "If there's a book that you want to read, but it hasn't been written yet, then you must write it.",
    '如果你想读一本书，而它还没有被写出来，那就由你来写。',
    'Toni Morrison',
  ),
  Quote(
    'Books are a uniquely portable magic.',
    '书是一种独一无二、可以随身携带的魔法。',
    'Stephen King',
  ),
  Quote(
    'If you only read the books that everyone else is reading, you can only think what everyone else is thinking.',
    '如果你只读大家都在读的书，就只能想大家都在想的事。',
    'Haruki Murakami',
  ),
  Quote(
    'A classic is a book that has never finished saying what it has to say.',
    '经典，就是一本永远没有把话说完的书。',
    'Italo Calvino',
  ),
  Quote(
    'Stories matter. Many stories matter.',
    '故事很重要。许许多多的故事，都很重要。',
    'Chimamanda Ngozi Adichie',
  ),
  Quote(
    'A reader lives a thousand lives before he dies. The man who never reads lives only one.',
    '读者在死前活过一千种人生；从不读书的人，只活过一种。',
    'George R. R. Martin',
  ),
  Quote(
    'Some day you will be old enough to start reading fairy tales again.',
    '总有一天，你会长大到可以重新开始读童话。',
    'C. S. Lewis',
  ),
  Quote(
    'Until I feared I would lose it, I never loved to read. One does not love breathing.',
    '直到我害怕失去阅读，我才爱上它。人是不会“爱”呼吸的。',
    'Harper Lee',
  ),
  Quote(
    "You don't have to burn books to destroy a culture. Just get people to stop reading them.",
    '想摧毁一种文化，不必烧书，只要让人们不再读书就行。',
    'Ray Bradbury',
  ),
  Quote(
    'A word after a word after a word is power.',
    '一个词接一个词接一个词，就是力量。',
    'Margaret Atwood',
  ),
  Quote(
    'The more that you read, the more things you will know. The more that you learn, the more places you will go.',
    '你读得越多，知道得越多；你学得越多，能去的地方越远。',
    'Dr. Seuss',
  ),
  Quote(
    'A good book is the precious life-blood of a master spirit.',
    '一本好书，是大师精神的宝贵血脉。',
    'John Milton',
  ),
  Quote(
    'I declare after all there is no enjoyment like reading!',
    '我敢说，世上没有哪种享受比得上读书！',
    'Jane Austen',
  ),
  Quote(
    'To have great poets, there must be great audiences too.',
    '要有伟大的诗人，也必须有伟大的读者。',
    'Walt Whitman',
  ),
  Quote(
    'A word is dead when it is said, some say. I say it just begins to live that day.',
    '有人说，话一出口，词就死了。我说，它恰恰从那天开始活过来。',
    'Emily Dickinson',
  ),
  Quote(
    'A poem begins in delight and ends in wisdom.',
    '一首诗始于愉悦，终于智慧。',
    'Robert Frost',
  ),
  Quote(
    'Genuine poetry can communicate before it is understood.',
    '真正的诗，在被理解之前就能传达。',
    'T. S. Eliot',
  ),
  Quote('Poetry makes nothing happen.', '诗什么也改变不了。', 'W. H. Auden'),
  Quote(
    'You think your pain and your heartbreak are unprecedented in the history of the world, but then you read.',
    '你以为自己的痛苦和心碎在世上前所未有——直到你开始读书。',
    'James Baldwin',
  ),
  Quote(
    'There are years that ask questions and years that answer.',
    '有些年份负责提问，有些年份负责回答。',
    'Zora Neale Hurston',
  ),
  Quote(
    'Life is not what one lived, but what one remembers and how one remembers it in order to recount it.',
    '生活不是一个人活过的样子，而是他记得的样子，以及他为了讲述而记得的方式。',
    'Gabriel García Márquez',
  ),
  Quote(
    'Google can bring you back 100,000 answers. A librarian can bring you back the right one.',
    '谷歌能给你带回十万个答案，图书管理员能给你带回正确的那一个。',
    'Neil Gaiman',
  ),
  Quote(
    'To have another language is to possess a second soul.',
    '多掌握一门语言，就是多拥有一个灵魂。',
    'Anonymous',
  ),
  Quote('A word to the wise is sufficient.', '对智者，一句话就够了。', 'Anonymous'),
  Quote(
    'A man ought to read just as inclination leads him; for what he reads as a task will do him little good.',
    '人应该顺着自己的兴致读书；把读书当任务，读了也收获不大。',
    'Samuel Johnson',
  ),
];
