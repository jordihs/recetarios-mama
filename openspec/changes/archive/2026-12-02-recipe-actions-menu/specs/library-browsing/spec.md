# Spec Delta

## ADDED Requirements

### Requirement: Recipe page actions
The recipe page's top bar SHALL show only the favorite toggle and "Editar" as buttons, plus a ⋮ menu with "Imprimir", "Exportar receta" and "Eliminar receta", which act as before. The recipe's title SHALL use the rest of the bar. While editing, the bar SHALL show none of these actions.

#### Scenario: Actions on the recipe page
- **WHEN** the user opens a recipe
- **THEN** the bar shows the favorite toggle, "Editar" and a ⋮ menu button, and no separate "Imprimir", "Exportar receta" or "Eliminar receta" buttons

#### Scenario: Actions from the menu
- **WHEN** the user opens the ⋮ menu on a recipe and chooses "Imprimir", "Exportar receta" or "Eliminar receta"
- **THEN** the same print dialog, export, or delete confirmation opens as before

#### Scenario: Longer title on a phone
- **WHEN** a recipe titled "Tortilla de patatas con cebolla" is opened on a phone-sized screen (360 px wide)
- **THEN** the title shows at least "Tortilla de" (with five buttons it showed about five letters)
