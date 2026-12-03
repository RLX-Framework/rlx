Item pictures of the inventory window.

One picture per item, named after the item: bread.png or bread.svg, weapon_pistol.png...
Square (256 x 256), transparent background. A .png is used before a .svg of the same name.
An item can also give its own picture: RLX.RegisterItem("x", { image = "https://..." }).

Without a picture, the item shows a line icon (../icons.js): the item's `icon`
(RLX.RegisterItem("donut", { label = "Donut", icon = "bread" })), otherwise one chosen
from its name or its weapon kind, otherwise a box.
