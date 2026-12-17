Item pictures of the inventory window.

One picture per item, named after the item: bread.png, weapon_pistol.png...
Formats: .png, .webp, .jpg or .svg (looked for in that order).
Square (256 x 256 is enough), transparent background for .png, .webp and .svg.
An item can also give its own picture: RLX.RegisterItem("x", { image = "https://..." }).

Without a picture, the item shows a line icon (../icons.js): the item's `icon`
(RLX.RegisterItem("donut", { label = "Donut", icon = "bread" })), otherwise one chosen
from its name or its weapon kind, otherwise a box.
