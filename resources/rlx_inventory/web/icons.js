// RLX item icons: drawn for RLX in a 24 x 24 grid, thin rounded strokes, no fill
// (the same family as the small drawings of the RLX website), each in its own
// soft colour (COLORS).
// An item without a picture (img/<item>.png or .svg, or `image` in its definition)
// shows one of these: `icon` in the item definition, then the item's own name, then a
// guess from its name or its weapon kind, then a box.
window.RLXIcons = (() => {
  const PATHS = {
    bread: 'M6 18v-7a4 4 0 0 1-1.5-3.1A3.9 3.9 0 0 1 8.4 4h7.2a3.9 3.9 0 0 1 3.9 3.9A4 4 0 0 1 18 11v7a1 1 0 0 1-1 1H7a1 1 0 0 1-1-1z M10 9.5l1.5 2 M13.5 9.5l1.5 2',
    bottle: 'M10 2.5h4 M10.5 2.5V5L8.6 7.6A3 3 0 0 0 8 9.4V20a1.5 1.5 0 0 0 1.5 1.5h5A1.5 1.5 0 0 0 16 20V9.4a3 3 0 0 0-.6-1.8L13.5 5V2.5 M8 12.5h8 M8 16.5h8',
    coffee: 'M5 9h11v5.5a4.5 4.5 0 0 1-4.5 4.5h-2A4.5 4.5 0 0 1 5 14.5z M16 10.5h1.5a2.5 2.5 0 0 1 0 5H16 M8.5 3c-.6 1 .6 2 0 3 M12 3c-.6 1 .6 2 0 3',
    bandage: 'M4.9 14.6l9.7-9.7a3.4 3.4 0 0 1 4.8 4.8l-9.7 9.7a3.4 3.4 0 0 1-4.8-4.8z M9.5 9.5l5 5 M11 12h.01 M12 11h.01 M12 13h.01 M13 12h.01',
    medkit: 'M4 8h16a1 1 0 0 1 1 1v10a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V9a1 1 0 0 1 1-1z M9 8V6a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v2 M12 11v6 M9 14h6',
    pill: 'M8.5 15.5l7-7 M5.2 18.8a4.2 4.2 0 0 1 0-6l6.4-6.4a4.2 4.2 0 0 1 6 6l-6.4 6.4a4.2 4.2 0 0 1-6 0z',
    phone: 'M9 3h6a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H9a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2z M11 18h2',
    radio: 'M9 7h6a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H9a2 2 0 0 1-2-2V9a2 2 0 0 1 2-2z M10 7V3 M10 11h4 M14 16a2 2 0 1 1-4 0 2 2 0 0 1 4 0z',
    idcard: 'M5 6h14a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2z M10.5 11a2 2 0 1 1-4 0 2 2 0 0 1 4 0z M5.8 15.6c.9-1.3 4.5-1.3 5.4 0 M13.5 10h4.5 M13.5 13h3.5',
    document: 'M7 3h7l4 4v13a1 1 0 0 1-1 1H7a1 1 0 0 1-1-1V4a1 1 0 0 1 1-1z M14 3v4h4 M9 12h6 M9 15.5h6',
    key: 'M10.5 12a3.5 3.5 0 1 1-7 0 3.5 3.5 0 0 1 7 0z M10.5 12H21 M17 12v3 M19.5 12v2',
    lockpick: 'M7.8 16.2a2.5 2.5 0 1 1-3.6 3.6 2.5 2.5 0 0 1 3.6-3.6z M7.8 16.2l9.7-9.7 M17.5 6.5 19 3.5 M14.5 9.5l2 2',
    wrench: 'M14.6 5.4a4 4 0 0 0-5 5L4.3 15.7a1.4 1.4 0 0 0 0 2l2 2a1.4 1.4 0 0 0 2 0l5.3-5.3a4 4 0 0 0 5-5l-2.4 2.4-2.6-.4-.4-2.6z',
    jerrycan: 'M7 5h7l5 5v9.5a1.5 1.5 0 0 1-1.5 1.5h-11A1.5 1.5 0 0 1 5 19.5V7a2 2 0 0 1 2-2z M9 5V3h4v2 M8.5 12.5l6 6 M14.5 12.5l-6 6',
    cash: 'M3 7h18v10H3z M14.5 12a2.5 2.5 0 1 1-5 0 2.5 2.5 0 0 1 5 0z M6 10v4 M18 10v4',
    coin: 'M20 12a8 8 0 1 1-16 0 8 8 0 0 1 16 0z M12 7.5v9 M14.5 9.6c-.5-.8-1.4-1.2-2.5-1.2-1.4 0-2.4.7-2.4 1.8s1 1.5 2.4 1.8 2.4.7 2.4 1.8-1 1.8-2.4 1.8c-1.1 0-2-.4-2.5-1.2',
    bag: 'M6 8h12l-1 12H7z M9 8V6.5a3 3 0 0 1 6 0V8',
    car: 'M4.5 14 6.2 9.4A2 2 0 0 1 8.1 8h7.8a2 2 0 0 1 1.9 1.4L19.5 14 M3 14h18v3.5a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1z M6.5 18.5v1.5 M17.5 18.5v1.5 M6 16h1.5 M16.5 16H18',
    clock: 'M20 12a8 8 0 1 1-16 0 8 8 0 0 1 16 0z M12 7.5V12l3 2',
    shield: 'M12 3 19 6v5c0 4.6-3 8.1-7 10-4-1.9-7-5.4-7-10V6z',
    cuffs: 'M10 15a4 4 0 1 1-8 0 4 4 0 0 1 8 0z M22 15a4 4 0 1 1-8 0 4 4 0 0 1 8 0z M8.5 11.5 10.5 7h3l2 4.5',
    pistol: 'M4 7h15a1 1 0 0 1 1 1v3H4a1 1 0 0 1-1-1V8a1 1 0 0 1 1-1z M6.5 11l-1.6 7.3a1 1 0 0 0 1 1.2h2.7a1 1 0 0 0 1-.8l.9-4.7h2a1.5 1.5 0 0 0 1.5-1.5V11 M10.5 14a2 2 0 0 0 3.5-1.5',
    knife: 'M20.5 3.5c-1 4-5.5 9-9.5 12l-3-3c3.5-4.5 8.5-8.5 12.5-9z M9.5 14l-5 5a1.4 1.4 0 0 0 2 2l5-5 M7 12.5l4.5 4.5',
    grenade: 'M16 13.5a5.5 5.5 0 1 1-11 0 5.5 5.5 0 0 1 11 0z M8.5 8.5V6h4v2.5 M12.5 6.5l4-2.5 2 2',
    ammo: 'M5 20v-9.5L6.5 6 8 10.5V20z M10.5 20v-9.5L12 6l1.5 4.5V20z M16 20v-9.5L17.5 6l1.5 4.5V20z M5 13h3 M10.5 13h3 M16 13h3',
    box: 'M12 3l8 4.5v9L12 21l-8-4.5v-9z M4 7.5 12 12l8-4.5 M12 12v9 M8 5.3l8 4.5',
    card: 'M5 6h14a2 2 0 0 1 2 2v8a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2z M3 10h18 M6.5 14.5h4 M15.5 14.5h2',
  }

  // The colour of each drawing: soft tones that read on the dark window.
  const COLORS = {
    bread: '#f2b45a', bottle: '#62bdf2', coffee: '#c99566', bandage: '#f29a9a', medkit: '#f06a6a', pill: '#e790d8',
    phone: '#94aaff', radio: '#7fd3a8', idcard: '#6fa8ff', document: '#dfe4ec', key: '#f5c84c', lockpick: '#b9c2d0',
    wrench: '#9fb3cc', jerrycan: '#f07d52', cash: '#6fcf8e', coin: '#f5c84c', bag: '#cfa77d', car: '#7fb6f5',
    clock: '#b9a2f5', shield: '#6fa8ff', cuffs: '#b9c2d0', pistol: '#aeb7c4', knife: '#c8d0da', grenade: '#93c26e',
    ammo: '#e0b458', box: '#cfa77d', card: '#f5c84c',
  }
  // Items of the same drawing told apart by their colour.
  const COLOR_BY_NAME = { license_card: '#7fd3a8', vehicle_papers: '#7fb6f5', house_key: '#e8a25c', dirty_money: '#d98a6a', badge: '#f5c84c', armor_vest: '#8fa3b8' }

  // The items RLX ships with.
  const BY_NAME = {
    bread: 'bread', water: 'bottle', bandage: 'bandage', medikit: 'medkit', phone: 'phone', radio: 'radio',
    id_card: 'idcard', jerrycan: 'jerrycan', lockpick: 'lockpick', repairkit: 'wrench',
    car_key: 'key', house_key: 'key', bank_card: 'card', license_card: 'idcard', vehicle_papers: 'document',
    cash: 'cash', dirty_money: 'cash', badge: 'shield', handcuffs: 'cuffs', armor_vest: 'shield',
  }

  // A guess from the item's name, for the items other resources add.
  const GUESS = [
    [/ammo|round|bullet|shell|cartridge/, 'ammo'],
    [/water|drink|soda|cola|juice|beer|wine|vodka|whisk|milk|bottle/, 'bottle'],
    [/coffee|tea|latte|cup/, 'coffee'],
    [/bread|burger|sandwich|food|donut|pizza|taco|apple|meat|fish|cake|chips|snack/, 'bread'],
    [/bandage|gauze/, 'bandage'],
    [/med|aid|heal|kit_ems/, 'medkit'],
    [/pill|drug|painkiller|tablet/, 'pill'],
    [/phone|tablet_phone/, 'phone'],
    [/radio|walkie/, 'radio'],
    [/card|license|licence|badge/, 'idcard'],
    [/cash|money|banknote|dollar/, 'cash'],
    [/coin|gold|chip|token/, 'coin'],
    [/paper|document|contract|note|letter|bill|invoice|receipt|ticket|map/, 'document'],
    [/lockpick|pick/, 'lockpick'],
    [/key/, 'key'],
    [/repair|wrench|tool|screwdriver|hammer|kit/, 'wrench'],
    [/fuel|jerry|petrol|gas/, 'jerrycan'],
    [/bag|backpack|pouch/, 'bag'],
    [/cuff|zip_?tie/, 'cuffs'],
    [/vest|armou?r|kevlar/, 'shield'],
    [/watch|clock/, 'clock'],
    [/car|vehicle|plate/, 'car'],
  ]
  const BY_KIND = { gun: 'pistol', melee: 'knife', throwable: 'grenade', tool: 'wrench' }

  function pick(it) {
    if (it.icon && PATHS[it.icon]) return it.icon
    if (BY_NAME[it.name]) return BY_NAME[it.name]
    if (it.weaponKind && BY_KIND[it.weaponKind]) return BY_KIND[it.weaponKind]
    const name = String(it.name || '').toLowerCase()
    for (const [re, icon] of GUESS) if (re.test(name)) return icon
    return 'box'
  }

  // An <svg> element for an item (or an icon name).
  function svg(itemOrName) {
    const name = typeof itemOrName === 'string' ? (PATHS[itemOrName] ? itemOrName : 'box') : pick(itemOrName || {})
    const NS = 'http://www.w3.org/2000/svg'
    const s = document.createElementNS(NS, 'svg')
    s.setAttribute('viewBox', '0 0 24 24')
    s.setAttribute('fill', 'none')
    s.setAttribute('stroke', 'currentColor')
    s.setAttribute('stroke-width', '1.4')
    s.setAttribute('stroke-linecap', 'round')
    s.setAttribute('stroke-linejoin', 'round')
    s.setAttribute('aria-hidden', 'true')
    s.dataset.icon = name
    const p = document.createElementNS(NS, 'path')
    p.setAttribute('d', PATHS[name])
    s.appendChild(p)
    return s
  }

  // The colour of an item's drawing (its name first, then its drawing).
  function color(itemOrName) {
    const it = typeof itemOrName === 'string' ? { icon: itemOrName } : (itemOrName || {})
    return COLOR_BY_NAME[it.name] || COLORS[pick(it)] || COLORS.box
  }

  return { pick, svg, color, names: Object.keys(PATHS) }
})()
