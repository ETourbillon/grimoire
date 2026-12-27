# Grimoire

ARPG roguelike tactique solo : tour par tour sur grille isométrique, builds à la Path of Exile, chimie de l'environnement. Projet personnel, mené seul, en Kanban. Répondre en français.

## Sources de vérité

- **Game design :** le [document de game design](https://claude.ai/code/artifact/272e801b-3f4d-49a0-9134-2805e6ef2896). Le lire avant de toucher à une mécanique. Ne pas trancher seul une de ses « Questions ouvertes ».
- **Mémoire du projet :** le brain, dans le vault Obsidian, dossier `01-Projects/Grimoire/_brain/`. Il n'est lisible que depuis le PC, pas depuis une session cloud. Commencer par son index.

## Étape en cours

Prototype, étape 1 « Le combat » : une grille, des PA et PM, une arme, trois compétences, trois types d'ennemis. On ne passe à la suivante que si celle-ci est fun. Assets basiques uniquement d'ici là.

## Règles d'architecture

- **Grille :** toute la logique passe par `TacticalGrid` (`src/grid/`). `SquareGrid` et `HexGrid` sont interchangeables et jouables côte à côte, le temps de choisir : aucun calcul propre à une forme de case ailleurs que dans sa classe.
- **Modificateurs :** un seul pipeline, un seul format pour l'arbre, les objets, les pouvoirs et l'environnement.
- **Contenu en données :** compétences, armes, ennemis et réactions chimiques vivent dans des fichiers de données, pas dans le code.
- **Règles séparées de l'affichage :** les règles de jeu tournent sans scène, pour être testées et simulées.
- **Hasard :** toujours un `RandomNumberGenerator` à graine transmis explicitement, jamais `randi()` ou `randf()`.
- **Mobile d'abord :** jouable au doigt, en paysage uniquement (`RotatePrompt` couvre l'écran en portrait), rendu `gl_compatibility`. Les entrées de jeu sont des événements tactiles ; la souris les simule sur PC.

## Combat

- `CombatState` porte toutes les règles, sans affichage ni hasard. Pour prévoir une action, la jouer sur une copie (`copy()`) : l'écran et les simulations font ainsi.
- Une compétence se vise par une direction depuis son lanceur, pas par une case : une attaque annoncée suit l'ennemi qu'on repousse.
- Phase ennemie : toutes les attaques annoncées se résolvent, puis chaque ennemi se place et annonce la suivante. Un poursuivant (`pursues`) court au moment de frapper.
- Toute action produit des `CombatEvent` : l'animation et le journal (`CombatLog`) n'ont pas d'autre source. Une nouvelle mécanique doit donc émettre les siens.
- Visuels : un SVG par entité dans `assets/entities/`, tourné vers la droite, les pieds au bas de l'image. Provisoires : pour en remplacer un, écraser le fichier ou changer `sprite` dans l'entité.
- Contenu : `data/` (compétences, armes, entités, rencontres), en `.tres` modifiables dans l'inspecteur. Après un réglage, relancer la simulation : le prudent doit gagner en perdant des PV, le fonceur doit parfois mourir, et aucune compétence ne doit disparaître.

## Conventions

- Godot 4.8, GDScript typé partout. Changer de version : `GODOT_VERSION` dans `.github/workflows/web.yml` et l'éditeur local, ensemble.
- Identifiants en anglais, commentaires et textes affichés en français.
- Versionner les fichiers `.uid` et `.import`, jamais `.godot/`.

## Commandes

```bash
godot --headless --path . --import                                   # après un clone ou un nouveau class_name
godot --headless --path . --script res://tests/run_tests.gd          # tests
godot --headless --path . --script res://tools/simulate.gd -- 30 1   # 30 combats simulés à partir de la graine 1, ajouter `hex` pour les hexagones
GODOT=godot tools/build_web.sh                                       # export web dans build/web
```

Un test est une méthode `test_*` dans un fichier `tests/test_*.gd` qui étend `TestSuite`.

## Intégration continue

`.github/workflows/web.yml` teste et exporte à chaque push. Un push sur `main` publie sur GitHub Pages si Pages est activé dans les réglages du dépôt. L'export est sans threads, car Pages ne permet pas les en-têtes COOP/COEP. L'option PWA de Godot reste désactivée : son service worker servirait d'anciennes versions. Le manifeste de `web/` suffit pour l'écran d'accueil.
