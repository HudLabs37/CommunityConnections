// UI strings. Listings stay in English for now; the browser's Translate covers them.
// Translations are a first pass and should be reviewed by native speakers.
export const LANGS = { en: 'English', fr: 'Français', es: 'Español', zh: '中文', pa: 'ਪੰਜਾਬੀ', tl: 'Tagalog' } as const
export type Lang = keyof typeof LANGS
type Dict = Record<string, string>

const en: Dict = {
  intro: "Tell us what's going on. We'll connect you to the best free local services and show you exactly how to get them, step by step.",
  tagline: 'Google gives you pages. We get you help. Built by the community, for the community.',
  me: 'I need help', other: "I'm helping someone else",
  placeholderMe: "e.g. I lost my job and I'm behind on rent", placeholderOther: 'e.g. My aunts are seniors and can no longer care for themselves',
  find: 'Find help', finding: 'Finding help…',
  emergency: 'In immediate danger? Call 9-1-1. Thinking about suicide? Call or text 9-8-8.',
  kind: 'What kind of help are you looking for?', howTo: 'How to get it', whoFor: "Who it's for:",
  call: 'Call', website: 'Visit website', best: 'Best match', helpful: 'Was this helpful?',
  map: 'Show help near me on a map', elig: 'Check what you may qualify for', tryThese: 'Not sure what to ask? Try one of these',
  add: 'Add a community connection', signin: 'Sign in to keep your searches', a11y: 'Accessibility',
  listingsNote: 'Service details are in English. Use your browser’s Translate for the full page.',
}
const fr: Dict = {
  intro: 'Dites-nous ce qui se passe. Nous vous mettons en lien avec les meilleurs services locaux gratuits et vous montrons comment y accéder, étape par étape.',
  tagline: 'Google vous donne des pages. Nous vous donnons de l’aide. Bâti par la communauté, pour la communauté.',
  me: 'J’ai besoin d’aide', other: 'J’aide quelqu’un d’autre',
  placeholderMe: 'ex. J’ai perdu mon emploi et je suis en retard sur mon loyer', placeholderOther: 'ex. Mes tantes sont âgées et ne peuvent plus s’occuper d’elles-mêmes',
  find: 'Trouver de l’aide', finding: 'Recherche…',
  emergency: 'En danger immédiat? Composez le 9-1-1. Pensées suicidaires? Appelez ou textez le 9-8-8.',
  kind: 'Quel type d’aide cherchez-vous?', howTo: 'Comment y accéder', whoFor: 'Pour qui :',
  call: 'Appeler', website: 'Site web', best: 'Meilleur choix', helpful: 'Était-ce utile?',
  map: 'Voir l’aide près de moi sur une carte', elig: 'Vérifier à quoi vous pourriez avoir droit', tryThese: 'Vous ne savez pas quoi demander? Essayez :',
  add: 'Ajouter une ressource communautaire', signin: 'Connectez-vous pour garder vos recherches', a11y: 'Accessibilité',
  listingsNote: 'Les fiches sont en anglais. Utilisez la traduction de votre navigateur pour toute la page.',
}
const es: Dict = {
  intro: 'Cuéntanos qué pasa. Te conectamos con los mejores servicios locales gratuitos y te mostramos cómo obtenerlos, paso a paso.',
  tagline: 'Google te da páginas. Nosotros te damos ayuda. Hecho por la comunidad, para la comunidad.',
  me: 'Necesito ayuda', other: 'Estoy ayudando a otra persona',
  placeholderMe: 'ej. Perdí mi trabajo y estoy atrasado con la renta', placeholderOther: 'ej. Mis tías son mayores y ya no pueden cuidarse solas',
  find: 'Buscar ayuda', finding: 'Buscando…',
  emergency: '¿En peligro inmediato? Llama al 9-1-1. ¿Pensamientos suicidas? Llama o envía un texto al 9-8-8.',
  kind: '¿Qué tipo de ayuda buscas?', howTo: 'Cómo obtenerlo', whoFor: 'Para quién:',
  call: 'Llamar', website: 'Sitio web', best: 'Mejor opción', helpful: '¿Te fue útil?',
  map: 'Ver ayuda cerca de mí en un mapa', elig: 'Ver para qué podrías calificar', tryThese: '¿No sabes qué preguntar? Prueba:',
  add: 'Agregar un recurso comunitario', signin: 'Inicia sesión para guardar tus búsquedas', a11y: 'Accesibilidad',
  listingsNote: 'Los detalles están en inglés. Usa el traductor de tu navegador para toda la página.',
}
const zh: Dict = {
  intro: '告诉我们您遇到的情况。我们会为您匹配最合适的免费本地服务，并一步步告诉您如何获得。',
  tagline: 'Google 给你网页，我们给你帮助。由社区建立，为社区服务。',
  me: '我需要帮助', other: '我在帮助别人',
  placeholderMe: '例如：我失业了，房租也拖欠了', placeholderOther: '例如：我的姑姑年纪大了，已经无法照顾自己',
  find: '寻找帮助', finding: '正在查找…',
  emergency: '有紧急危险？请拨打 9-1-1。有自杀念头？请拨打或发短信至 9-8-8。',
  kind: '您需要哪类帮助？', howTo: '如何获得', whoFor: '适用对象：',
  call: '拨打', website: '访问网站', best: '最佳匹配', helpful: '这对您有帮助吗？',
  map: '在地图上查看附近的帮助', elig: '看看您可能符合哪些资格', tryThese: '不知道怎么问？试试这些：',
  add: '添加社区资源', signin: '登录以保存搜索记录', a11y: '无障碍',
  listingsNote: '服务详情为英文。请使用浏览器的翻译功能翻译整个页面。',
}
const pa: Dict = {
  intro: 'ਸਾਨੂੰ ਦੱਸੋ ਕੀ ਹੋ ਰਿਹਾ ਹੈ। ਅਸੀਂ ਤੁਹਾਨੂੰ ਸਭ ਤੋਂ ਵਧੀਆ ਮੁਫ਼ਤ ਸਥਾਨਕ ਸੇਵਾਵਾਂ ਨਾਲ ਜੋੜਾਂਗੇ ਅਤੇ ਕਦਮ-ਦਰ-ਕਦਮ ਦੱਸਾਂਗੇ ਕਿ ਉਹ ਕਿਵੇਂ ਲੈਣੀਆਂ ਹਨ।',
  tagline: 'Google ਤੁਹਾਨੂੰ ਪੰਨੇ ਦਿੰਦਾ ਹੈ। ਅਸੀਂ ਤੁਹਾਨੂੰ ਮਦਦ ਦਿੰਦੇ ਹਾਂ। ਭਾਈਚਾਰੇ ਵੱਲੋਂ, ਭਾਈਚਾਰੇ ਲਈ।',
  me: 'ਮੈਨੂੰ ਮਦਦ ਚਾਹੀਦੀ ਹੈ', other: 'ਮੈਂ ਕਿਸੇ ਹੋਰ ਦੀ ਮਦਦ ਕਰ ਰਿਹਾ/ਰਹੀ ਹਾਂ',
  placeholderMe: 'ਜਿਵੇਂ: ਮੇਰੀ ਨੌਕਰੀ ਚਲੀ ਗਈ ਅਤੇ ਕਿਰਾਇਆ ਬਕਾਇਆ ਹੈ', placeholderOther: 'ਜਿਵੇਂ: ਮੇਰੀਆਂ ਭੂਆ ਬਜ਼ੁਰਗ ਹਨ ਅਤੇ ਆਪਣੀ ਦੇਖਭਾਲ ਨਹੀਂ ਕਰ ਸਕਦੀਆਂ',
  find: 'ਮਦਦ ਲੱਭੋ', finding: 'ਲੱਭ ਰਹੇ ਹਾਂ…',
  emergency: 'ਫ਼ੌਰੀ ਖ਼ਤਰੇ ਵਿੱਚ ਹੋ? 9-1-1 ਤੇ ਕਾਲ ਕਰੋ। ਖੁਦਕੁਸ਼ੀ ਦੇ ਵਿਚਾਰ? 9-8-8 ਤੇ ਕਾਲ ਜਾਂ ਟੈਕਸਟ ਕਰੋ।',
  kind: 'ਤੁਹਾਨੂੰ ਕਿਸ ਕਿਸਮ ਦੀ ਮਦਦ ਚਾਹੀਦੀ ਹੈ?', howTo: 'ਇਹ ਕਿਵੇਂ ਲੈਣੀ ਹੈ', whoFor: 'ਕਿਸ ਲਈ:',
  call: 'ਕਾਲ ਕਰੋ', website: 'ਵੈੱਬਸਾਈਟ', best: 'ਸਭ ਤੋਂ ਵਧੀਆ', helpful: 'ਕੀ ਇਹ ਮਦਦਗਾਰ ਸੀ?',
  map: 'ਨਕਸ਼ੇ ਤੇ ਨੇੜੇ ਦੀ ਮਦਦ ਵੇਖੋ', elig: 'ਵੇਖੋ ਤੁਸੀਂ ਕਿਸ ਲਈ ਯੋਗ ਹੋ ਸਕਦੇ ਹੋ', tryThese: 'ਪਤਾ ਨਹੀਂ ਕੀ ਪੁੱਛਣਾ ਹੈ? ਇਹ ਅਜ਼ਮਾਓ:',
  add: 'ਭਾਈਚਾਰਕ ਸਰੋਤ ਜੋੜੋ', signin: 'ਆਪਣੀਆਂ ਖੋਜਾਂ ਸੰਭਾਲਣ ਲਈ ਸਾਈਨ ਇਨ ਕਰੋ', a11y: 'ਪਹੁੰਚਯੋਗਤਾ',
  listingsNote: 'ਸੇਵਾ ਵੇਰਵੇ ਅੰਗਰੇਜ਼ੀ ਵਿੱਚ ਹਨ। ਪੂਰੇ ਪੰਨੇ ਲਈ ਆਪਣੇ ਬ੍ਰਾਊਜ਼ਰ ਦਾ ਅਨੁਵਾਦ ਵਰਤੋ।',
}
const tl: Dict = {
  intro: 'Sabihin sa amin ang nangyayari. Ikokonekta ka namin sa pinakamahusay na libreng lokal na serbisyo at ipapakita kung paano ito makukuha, hakbang-hakbang.',
  tagline: 'Pahina ang bigay ng Google. Tulong ang bigay namin. Gawa ng komunidad, para sa komunidad.',
  me: 'Kailangan ko ng tulong', other: 'Tumutulong ako sa iba',
  placeholderMe: 'hal. Nawalan ako ng trabaho at hindi ko na mabayaran ang upa', placeholderOther: 'hal. Matanda na ang mga tita ko at hindi na nila kayang alagaan ang sarili',
  find: 'Humanap ng tulong', finding: 'Naghahanap…',
  emergency: 'Nasa agarang panganib? Tumawag sa 9-1-1. Nag-iisip ng pagpapakamatay? Tumawag o mag-text sa 9-8-8.',
  kind: 'Anong uri ng tulong ang hinahanap mo?', howTo: 'Paano ito makukuha', whoFor: 'Para kanino:',
  call: 'Tumawag', website: 'Website', best: 'Pinakaangkop', helpful: 'Nakatulong ba ito?',
  map: 'Ipakita ang tulong malapit sa akin sa mapa', elig: 'Alamin kung saan ka maaaring kwalipikado', tryThese: 'Hindi sigurado kung ano ang itatanong? Subukan ang mga ito:',
  add: 'Magdagdag ng community resource', signin: 'Mag-sign in para i-save ang mga hinanap mo', a11y: 'Accessibility',
  listingsNote: 'Nasa Ingles ang mga detalye. Gamitin ang Translate ng browser para sa buong pahina.',
}
const DICTS: Record<Lang, Dict> = { en, fr, es, zh, pa, tl }
export const translate = (lang: Lang) => (key: string) => DICTS[lang][key] ?? en[key] ?? key
