# Grimoire

ARPG roguelike tactique solo : tour par tour sur grille isométrique, builds à la Path of Exile, chimie de l'environnement. Projet personnel, mené seul, en Kanban. Répondre en français.

## Sources de vérité

- **Game design :** le [document de game design](https://claude.ai/code/artifact/272e801b-3f4d-49a0-9134-2805e6ef2896). Le lire avant de toucher à une mécanique. Ne pas trancher seul une de ses « Questions ouvertes ».
- **Mémoire du projet :** le brain, dans le vault Obsidian, dossier `01-Projects/Grimoire/_brain/`. Il n'est lisible que depuis le PC, pas depuis une session cloud. Commencer par son index.

## Étape en cours

Prototype, essai de la boucle « Consommer ou grandir » : une run de 8 combats, une seule attaque portée par le bras du héros, des cadavres à consommer pour la faire muter ou à laisser pour l'expérience, un arbre à 4 dévotions (feu, foudre, froid, eau), des monstres qui agissent sans prévenir. Elle remplace les armes et l'arbre de l'étape 2. On ne passe à la suite que si elle est fun. Assets basiques uniquement d'ici là.

## Règles d'architecture

- **Grille :** cases hexagonales, choisies après essai face aux carrées. Toute la géométrie passe par `HexGrid` (`src/grid/`) : aucun calcul de case ailleurs.
- **Modificateurs :** un seul pipeline, un seul format pour l'arbre, les mutations, les objets, les pouvoirs et l'environnement.
- **Contenu en données :** compétences, mutations, ennemis et réactions chimiques vivent dans des fichiers de données, pas dans le code.
- **Règles séparées de l'affichage :** les règles de jeu tournent sans scène, pour être testées et simulées.
- **Hasard :** toujours un `RandomNumberGenerator` à graine transmis explicitement, jamais `randi()` ou `randf()`.
- **Mobile d'abord :** jouable au doigt, en paysage uniquement (`RotatePrompt` couvre l'écran en portrait), rendu `gl_compatibility`. Les entrées de jeu sont des événements tactiles ; la souris les simule sur PC.

## Combat

- `CombatState` porte toutes les règles, sans affichage ni hasard. Pour prévoir une action, la jouer sur une copie (`copy()`) : l'écran et les simulations font ainsi.
- `seen_by_player()` donne le combat sans les ennemis cachés : tout ce que l'écran montre avant d'agir en vient, pour ne rien trahir.
- Une compétence se vise par une direction depuis son lanceur, ou pour `Shape.TARGET` par l'écart vers une case à portée (`aims()`). Rien n'arrête une attaque `TARGET` en chemin.
- Un monstre n'annonce rien : `CombatAi.take_turn` le fait agir dès qu'il en a l'occasion, une action par tour. Toucher un monstre montre les cases qu'il peut frapper (`threatened_cells`), jamais son intention. Apprendre à les connaître fait partie du jeu.
- Une zone dangereuse est un détour pour un monstre, jamais un mur : sinon il attend sans fin.
- Phase ennemie (`play_enemies`) : les états du joueur le blessent, puis chaque ennemi joue, subit les auras et ses propres états. Ensuite le terrain évolue et les cadavres vieillissent.
- Un mort laisse un cadavre (`corpses`) pendant 3 tours. Disparu ou détruit, il donne son expérience ; consommé, dévoré ou relevé, elle est perdue. Le héros en consomme un par combat.
- Toute action produit des `CombatEvent` : l'animation et le journal (`CombatLog`) n'ont pas d'autre source. Une nouvelle mécanique doit donc émettre les siens.
- Visuels : un SVG par entité dans `assets/entities/`, tourné vers la droite, les pieds au bas de l'image. Provisoires : pour en remplacer un, écraser le fichier ou changer `sprite` dans l'entité. Le bras du héros n'est pas une image : `ArmPainter` le trace d'après ses chiffres (`Arm`), sur le board comme dans les aperçus.
- Contenu : `data/` (run, compétences, mutations, entités, rencontre, arbre, affinités, états), en `.tres` modifiables dans l'inspecteur. Après un réglage, relancer la simulation : consommer doit gagner souvent, ne jamais consommer doit rester possible mais plus dur, et aucun combat ne doit être « sans fin ».

## Terrain et brûlures

- `data/terrain/` : au plus un terrain par case (`CombatState.terrain`), avec sa réserve dans `gauges` (résistance d'un rocher, brûlures que l'eau absorbe, tours des flammes). La vapeur est une couche à part (`steam`), comme les traces de cendre (`tracks`). Les groupes à poser sont dans la rencontre (`EncounterData.terrain`).
- Un terrain agit quand on y entre (`_enter`), case par case, qu'on marche ou qu'on soit poussé : tout déplacement passe par `_travel`.
- Brûlures : infligées à la fin du tour de leur porteur, puis consommées. Au-delà de 5 (`StatusData.ignites_above`), il est « en feu » : la moitié seulement est consommée.
- Caché (`is_hidden`) : petite entité dans les herbes, ou n'importe qui dans la vapeur. Attaquer ou être blessé révèle, jusqu'à la fin du tour ou au prochain déplacement.
- La ferveur fait exploser les brûlures (au-delà de 5) et la vapeur. La radiance brûle à chaque tour les ennemis proches. Consommer les brûlures et l'Éclat (`harvest`, `sunburst`) restent dans le moteur, en réserve pour les futures compétences.
- Force des monstres : un pourcentage de `FightSettings`, qui devient des modificateurs de PV, dégâts, PA et PM.

## Run

- `RunState` (`src/run/`) porte toute la run sans affichage : rencontres, expérience, mutations, niveaux. Elle vit des événements du combat (`absorb`) et se rejoue avec la même graine. Ses règles sont dans `data/run.tres`.
- `RunSave` garde la run entre deux combats, ressources désignées par leur chemin. Renommer un fichier de mutation ou de nœud rend les sauvegardes illisibles : le jeu en recommence alors une.
- Un monstre durcit à chaque combat (`CombatEntity.grow`), en bonus fixes : des pourcentages s'additionneraient avec les autres au lieu de se multiplier.
- `RunScreen` affiche ce que la run attend (rencontre, mutation, bilan), `CombatScreen` le combat.

## Build

- `CharacterBuild` (`src/build/`) réunit le niveau, les nœuds de l'arbre et les mutations du bras. Il ne fait qu'émettre des `StatModifier`, que `CombatEntity` ajoute à ceux de la créature.
- L'attaque du héros (`data/skills/strike.tres`) partage sa puissance entre ses coups (`shares_power`). Portée, zone, coups et coût ne descendent jamais sous 1 : un malus impayable coûte de la puissance.
- Une mutation (`data/mutations/`) appartient à une ou deux familles, celles des monstres qui la donnent. Elle change la forme du bras, jamais l'élément : n'importe quelle forme doit se jouer avec n'importe quel élément.
- L'arbre ne porte que les dévotions et les stats. C'est un cercle : `angle` donne la branche d'un nœud, `ring` son anneau, `kind` sa forme. Un passage (`links`) se parcourt dans les deux sens et ne s'écrit que d'un côté ; `BuildCatalog.neighbors()` les lit. Un nœud pris ne se rend pas.
- Tout chiffre d'une entité ou d'une compétence se lit par `stat()` ou `skill_stat()`, jamais directement dans les données : l'arbre, le bras et les états peuvent le modifier.
- Une affinité (`data/affinities/`) s'éveille quand ses dévotions atteignent un seuil, et transforme toutes les attaques. La ferveur, mélange du feu et de l'eau, les remplace.
- Un état (`data/statuses/`) se compte en charges et émet lui aussi des modificateurs.

## Carte aléatoire

- `FightSettings` règle un combat : taille du board, densité d'ennemis et de décor, force des monstres. Les densités sont des pourcentages du groupe prévu par la run et de la rencontre (`EncounterData`), rapportés à la surface. Ses valeurs par défaut sont le combat de référence, celui des tests et des simulations ; `data/fight_settings.tres` donne les réglages au lancement du jeu.
- Le bouton « Carte » relance le combat en cours depuis son début avec d'autres réglages.
- `EncounterBuilder` tire la carte avec la graine et ces réglages. Tout réglage permis doit donner une carte jouable (`test_encounter.gd`).
- `MapPanel` modifie les réglages à côté du board, redessiné à chaque changement.
- Ordre du tour : le joueur, puis les ennemis dans l'ordre de `CombatState.entities`, tiré avec la carte. `TurnOrderView` l'affiche d'après ce que montre `BoardView` : un ennemi caché y reste un « ? ».
- `BoardView` défile et zoome : ne jamais supposer que tout le board est à l'écran. Ce qui se passe hors de l'écran ne prend pas de temps. Les gestes passent par `TouchGesture`, commun avec l'arbre.

## Conventions

- Godot 4.8, GDScript typé partout. Changer de version : `GODOT_VERSION` dans `.github/workflows/web.yml` et l'éditeur local, ensemble.
- Identifiants en anglais, commentaires et textes affichés en français.
- Dans les ressources de `data/`, `Array[String]` et jamais `PackedStringArray` : Godot 4.8 en perd le contenu à l'export web.
- Versionner les fichiers `.uid` et `.import`, jamais `.godot/`.

## Commandes

```bash
godot --headless --path . --import                                   # après un clone ou un nouveau class_name
godot --headless --path . --script res://tests/run_tests.gd          # tests
godot --headless --path . --script res://tools/simulate.gd -- 6 1 toujours   # 6 runs simulées par façon de jouer dont le nom contient « toujours » (toujours, moitié, jamais × feu, froid, foudre, eau, corps), à partir de la graine 1. Environ 10 s par run : lancer plusieurs noms en parallèle. Ensuite, dans l'ordre : force des monstres en %, taille, ennemis en %, décor en %
GODOT=godot tools/build_web.sh                                       # export web dans build/web
```

Un test est une méthode `test_*` dans un fichier `tests/test_*.gd` qui étend `TestSuite`.

## Intégration continue

`.github/workflows/web.yml` teste et exporte à chaque push. Un push sur `main` publie sur GitHub Pages si Pages est activé dans les réglages du dépôt. L'export est sans threads, car Pages ne permet pas les en-têtes COOP/COEP. L'option PWA de Godot reste désactivée : son service worker servirait d'anciennes versions. Le manifeste de `web/` suffit pour l'écran d'accueil.
