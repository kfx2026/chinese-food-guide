// Generate SVG dish card images for missing food images
const fs = require('fs');
const path = require('path');
const dir = 'E:/网站源码/网站源码/中国美食/images';

const dishes = [
  // === Beijing (deep red/gold) ===
  { f: 'beijing-peking-duck.svg', zh: '北京烤鸭', en: 'Peking Duck', emoji: '🦆', c: ['#7a1f1f', '#3a1010', '#1a3a2a'] },
  { f: 'beijing-zhajiangmian.svg', zh: '老北京炸酱面', en: 'Zhajiangmian', emoji: '🍜', c: ['#7a1f1f', '#3a1010', '#1a3a2a'] },
  { f: 'beijing-shuan-yangrou.svg', zh: '老北京涮羊肉', en: 'Instant-Boiled Mutton', emoji: '🍲', c: ['#7a1f1f', '#3a1010', '#1a3a2a'] },
  { f: 'beijing-luzhu.svg', zh: '卤煮火烧', en: 'Luzhu Huoshao', emoji: '🥘', c: ['#7a1f1f', '#3a1010', '#1a3a2a'] },
  { f: 'beijing-jingjiang-rousi.svg', zh: '京酱肉丝', en: 'Jingjiang Rousi', emoji: '🥩', c: ['#7a1f1f', '#3a1010', '#1a3a2a'] },
  { f: 'beijing-douzhi-jiaoquan.svg', zh: '豆汁儿配焦圈', en: 'Douzhi & Jiaoquan', emoji: '🥯', c: ['#7a1f1f', '#3a1010', '#1a3a2a'] },
  // === Guangzhou (Cantonese green) ===
  { f: 'guangzhou-baiqieji.svg', zh: '白切鸡', en: 'White-cut Chicken', emoji: '🍗', c: ['#1f6a4a', '#0f3a2a', '#1a2a3a'] },
  { f: 'guangzhou-shaoe.svg', zh: '烧鹅', en: 'Roast Goose', emoji: '🦆', c: ['#1f6a4a', '#0f3a2a', '#1a2a3a'] },
  { f: 'guangzhou-xiajiao.svg', zh: '虾饺', en: 'Shrimp Dumpling', emoji: '🥟', c: ['#1f6a4a', '#0f3a2a', '#1a2a3a'] },
  { f: 'guangzhou-changfen.svg', zh: '肠粉', en: 'Rice Noodle Roll', emoji: '🍥', c: ['#1f6a4a', '#0f3a2a', '#1a2a3a'] },
  { f: 'guangzhou-laohuo-tang.svg', zh: '老火靓汤', en: 'Cantonese Slow-cooked Soup', emoji: '🍲', c: ['#1f6a4a', '#0f3a2a', '#1a2a3a'] },
  { f: 'guangzhou-tingzai-zhou.svg', zh: '艇仔粥', en: 'Sampan Congee', emoji: '🥣', c: ['#1f6a4a', '#0f3a2a', '#1a2a3a'] },
  // === Xian (Tang earth tones) ===
  { f: 'xian-paomo.svg', zh: '羊肉泡馍', en: 'Yangrou Paomo', emoji: '🍲', c: ['#8a5a1a', '#4a3010', '#1a3a2a'] },
  { f: 'xian-roujiamo.svg', zh: '肉夹馍', en: 'Roujiamo', emoji: '🥙', c: ['#8a5a1a', '#4a3010', '#1a3a2a'] },
  { f: 'xian-liangpi.svg', zh: '凉皮', en: 'Liangpi', emoji: '🍝', c: ['#8a5a1a', '#4a3010', '#1a3a2a'] },
  { f: 'xian-biangbiang.svg', zh: 'Biangbiang面', en: 'Biang Biang Noodles', emoji: '🍜', c: ['#8a5a1a', '#4a3010', '#1a3a2a'] },
  { f: 'xian-huluji.svg', zh: '葫芦鸡', en: 'Hulu Chicken', emoji: '🍗', c: ['#8a5a1a', '#4a3010', '#1a3a2a'] },
  { f: 'xian-zenggao.svg', zh: '甑糕', en: 'Zeng Gao', emoji: '🍮', c: ['#8a5a1a', '#4a3010', '#1a3a2a'] },
  // === Fujian (sea blue) ===
  { f: 'fujian-fotiaoqiang.svg', zh: '佛跳墙', en: 'Buddha Jumps Over the Wall', emoji: '🍲', c: ['#1f4a6a', '#102a3a', '#3a2a1a'] },
  { f: 'fujian-hailijian.svg', zh: '海蛎煎', en: 'Oyster Omelette', emoji: '🍳', c: ['#1f4a6a', '#102a3a', '#3a2a1a'] },
  { f: 'fujian-shachamian.svg', zh: '沙茶面', en: 'Satay Noodles', emoji: '🍜', c: ['#1f4a6a', '#102a3a', '#3a2a1a'] },
  { f: 'fujian-tusundong.svg', zh: '土笋冻', en: 'Sea Worm Jelly', emoji: '🪸', c: ['#1f4a6a', '#102a3a', '#3a2a1a'] },
  // === Province cards ===
  { f: 'guangzhou-card.svg', zh: '广东·广州', en: 'Guangdong', emoji: '🥟', c: ['#1f6a4a', '#0f3a2a', '#1a2a3a'] },
  { f: 'xian-card.svg', zh: '陕西·西安', en: 'Shaanxi', emoji: '🥙', c: ['#8a5a1a', '#4a3010', '#1a3a2a'] },
];

let ok = 0;
for (const d of dishes) {
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="600" height="450" viewBox="0 0 600 450">
<defs>
<linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
<stop offset="0%" stop-color="${d.c[0]}"/>
<stop offset="55%" stop-color="${d.c[1]}"/>
<stop offset="100%" stop-color="${d.c[2]}"/>
</linearGradient>
</defs>
<rect width="600" height="450" fill="url(#bg)"/>
<circle cx="300" cy="200" r="120" fill="#faf8f5" opacity="0.06"/>
<text x="300" y="225" font-size="110" text-anchor="middle" font-family="'Segoe UI Emoji','Apple Color Emoji',serif">${d.emoji}</text>
<text x="300" y="330" font-family="'Microsoft YaHei','SimHei',serif" font-size="44" fill="#faf8f5" text-anchor="middle" font-weight="bold">${d.zh}</text>
<text x="300" y="376" font-family="Arial,sans-serif" font-size="19" fill="rgba(250,248,245,0.65)" text-anchor="middle">${d.en}</text>
</svg>
`;
  fs.writeFileSync(path.join(dir, d.f), svg, 'utf8');
  ok++;
}
console.log('Generated ' + ok + ' SVG dish images');
