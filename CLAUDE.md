# Grimoire

ARPG roguelike tactique solo : tour par tour sur grille isométrique, builds à la Path of Exile, chimie de l'environnement. Projet personnel, mené seul, en Kanban. Répondre en français.

## Sources de vérité

- **Game design :** le [document de game design](https://claude.ai/code/artifact/272e801b-3f4d-49a0-9134-2805e6ef2896). Le lire avant de toucher à une mécanique. Ne pas trancher seul une de ses « Questions ouvertes ».
- **Mémoire du projet :** le brain, dans le vault Obsidian, dossier `01-Projects/Grimoire/_brain/`. Il n'est lisible que depuis le PC, pas depuis une session cloud. Commencer par son index.

## Étape en cours

Prototype, étape 2 « Le build » : trois armes avec leurs compétences, deux dévotions (foi et béatitude), leur mélange et la radiance, un arbre de 32 nœuds et 8 points, et une première version du terrain (herbes, rocher, eau, ronces). L'étape 1 « Le combat » est validée. On ne passe à la suivante que si celle-ci est fun. Assets basiques uniquement d'ici là.

## Règles d'architecture

- **Grille :** cases hexagonales, choisies après essai face aux carrées. Toute la géométrie passe par `HexGrid` (`src/grid/`) : aucun calcul de case ailleurs.
- **Modificateurs :** un seul pipeline, un seul format pour l'arbre, les objets, les pouvoirs et l'environnement.
- **Contenu en données :** compétences, armes, ennemis et réactions chimiques vivent dans des fichiers de données, pas dans le code.
- **Règles séparées de l'affichage :** les règles de jeu tournent sans scène, pour être testées et simulées.
- **Hasard :** toujours un `RandomNumberGenerator` à graine transmis explicitement, jamais `randi()` ou `randf()`.
- **Mobile d'abord :** jouable au doigt, en paysage uniquement (`RotatePrompt` couvre l'écran en portrait), rendu `gl_compatibility`. Les entrées de jeu sont des événements tactiles ; la souris les simule sur PC.

## Combat

- `CombatState` porte toutes les règles, sans affichage ni hasard. Pour prévoir une action, la jouer sur une copie (`copy()`) : l'écran et les simulations font ainsi.
- `seen_by_player()` donne le combat sans les ennemis cachés : tout ce que l'écran montre avant d'agir en vient, pour ne rien trahir.
- Une compétence se vise par une direction depuis son lanceur, pas par une case : une attaque annoncée suit l'ennemi qu'on repousse.
- Phase ennemie : les états du joueur le blessent, chaque ennemi joue l'attaque annoncée (autant de fois que ses PA le permettent, au moins une) puis subit ses propres états, et le terrain évolue. Ensuite chaque ennemi se place et annonce la suivante. Un poursuivant (`pursues`) court au moment de frapper.
- Toute action produit des `CombatEvent` : l'animation et le journal (`CombatLog`) n'ont pas d'autre source. Une nouvelle mécanique doit donc émettre les siens.
- Visuels : un SVG par entité dans `assets/entities/`, tourné vers la droite, les pieds au bas de l'image. Provisoires : pour en remplacer un, écraser le fichier ou changer `sprite` dans l'entité.
- Contenu : `data/` (compétences, armes, entités, rencontres, arbre, affinités, états), en `.tres` modifiables dans l'inspecteur. Après un réglage, relancer la simulation : le prudent doit gagner en perdant des PV, le fonceur doit parfois mourir, aucune compétence ne doit disparaître, et chaque build doit garder son rythme (la ferveur rapide et risquée, l'eau lente et sûre, la radiance près des ennemis).

## Terrain et brûlures

- `data/terrain/` : au plus un terrain par case (`CombatState.terrain`), avec sa réserve dans `gauges` (résistance d'un rocher, brûlures que l'eau absorbe, tours des flammes). La vapeur est une couche à part (`steam`), comme les traces de cendre (`tracks`). Les groupes à poser sont dans la rencontre (`EncounterData.terrain`).
- Un terrain agit quand on y entre (`_enter`), case par case, qu'on marche ou qu'on soit poussé : tout déplacement passe par `_travel`.
- Brûlures : infligées à la fin du tour de leur porteur, puis consommées. Au-delà de 5 (`StatusData.ignites_above`), il est « en feu » : la moitié seulement est consommée.
- Caché (`is_hidden`) : petite entité dans les herbes, ou n'importe qui dans la vapeur. Attaquer ou être blessé révèle, jusqu'à la fin du tour ou au prochain déplacement.
- La ferveur fait exploser les brûlures (au-delà de 5) et la vapeur. La radiance les consomme pour remplir l'Éclat (`AffinityData.skills`, `gauge_max`).
- Force des monstres : un pourcentage de `FightSettings`, qui devient des modificateurs de PV, dégâts, PA et PM.

## Build

- `CharacterBuild` (`src/build/`) assemble une arme et des nœuds pris dans `data/build_catalog.tres`. Il ne fait qu'émettre des `StatModifier`, que `CombatEntity` ajoute à ceux de la créature.
- L'arbre est un cercle : `angle` donne le secteur d'un nœud, `ring` son degré de spécialisation, `kind` sa forme. Un passage (`links`) se parcourt dans les deux sens et ne s'écrit que d'un côté ; `BuildCatalog.neighbors()` les lit. `TreeView` ne montre que des icônes (`assets/tree/`, provisoires), le détail s'affiche à côté.
- Une arme porte son attaque de base et sa compétence secondaire (`WeaponData.skills`). `common_skills`, dans le catalogue, tient lieu des autres pièces d'équipement en attendant.
- Un nœud vise une famille de capacités (`SkillData.FAMILIES` : mêlée, allonge, rafale, choc, tir) ou un tag d'arme, jamais une compétence précise.
- Tout chiffre d'une entité ou d'une compétence se lit par `stat()` ou `skill_stat()`, jamais directement dans les données : l'arbre, l'arme et les états peuvent le modifier.
- Une affinité (`data/affinities/`) s'éveille quand ses dévotions (`faith`, `beatitude`) atteignent un seuil, et transforme toutes les attaques. L'arbre ne l'annonce pas : seul le grimoire donne des indices. Un mélange remplace les éléments purs.
- Un état (`data/statuses/`) se compte en charges et émet lui aussi des modificateurs.
- Changer de build rejoue le même combat, pour comparer.

## Carte aléatoire

- `FightSettings` règle un combat : taille du board, densité d'ennemis et de décor, force des monstres. Les densités sont des pourcentages de la rencontre (`EncounterData`), rapportés à la surface. Ses valeurs par défaut sont le combat de référence, celui des tests et des simulations ; `data/fight_settings.tres` donne les réglages au lancement du jeu.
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
godot --headless --path . --script res://tools/simulate.gd -- 6 1 eau   # 6 combats simulés par build dont le nom contient « eau », à partir de la graine 1 (sans nom : tous, plusieurs minutes). Ensuite, dans l'ordre : force des monstres en %, taille, ennemis en %, décor en %
GODOT=godot tools/build_web.sh                                       # export web dans build/web
```

Un test est une méthode `test_*` dans un fichier `tests/test_*.gd` qui étend `TestSuite`.

## Intégration continue

`.github/workflows/web.yml` teste et exporte à chaque push. Un push sur `main` publie sur GitHub Pages si Pages est activé dans les réglages du dépôt. L'export est sans threads, car Pages ne permet pas les en-têtes COOP/COEP. L'option PWA de Godot reste désactivée : son service worker servirait d'anciennes versions. Le manifeste de `web/` suffit pour l'écran d'accueil.
