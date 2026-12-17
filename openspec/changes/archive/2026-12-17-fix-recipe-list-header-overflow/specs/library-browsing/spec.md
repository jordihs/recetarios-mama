## MODIFIED Requirements

### Requirement: Recipe list modes
A chapter's recipe list SHALL default to a detailed view (thumbnail, title, description) and offer a "Solo títulos" switch for a compact title-only list. The choice applies to that chapter for the current session. The list's header (title, add-recipe action and the switch with its label) SHALL fit the screen width: when it doesn't fit on one line it continues on a second line instead of overflowing.

#### Scenario: Switch to titles only
- **WHEN** the user turns on "Solo títulos"
- **THEN** recipes are listed as compact title rows, and turning it off restores the detailed rows

#### Scenario: Header on a phone
- **WHEN** a chapter with recipes is shown on a phone-width screen
- **THEN** "Recetas", the add-recipe action, the switch and "Solo títulos" are all fully visible, with nothing cut off

#### Scenario: Header on a wide screen
- **WHEN** a chapter with recipes is shown on a desktop-width window
- **THEN** the whole header is on one line
