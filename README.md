<p align="center">
  <img src="docs/icon.png" width="128" alt="Icône de Corral">
</p>

<h1 align="center">Corral</h1>

<p align="center">Gestionnaire de fenêtres pour macOS : grille, positions au clavier, déplacement à la souris et dispositions.</p>

<p align="center">
  macOS 13+ · Swift · application de la barre des menus · aucune donnée collectée
</p>

Petit gestionnaire de fenêtres pour macOS, inspiré de Lasso. L'app vit dans la barre des menus (icône de grille) et n'a pas d'icône dans le Dock.

- **Grille** : `⌃⌥L` affiche une grille sur chaque écran. Tu sélectionnes des cases à la souris (cliquer-glisser) et la fenêtre active prend exactement cette zone.
- **Positions prédéfinies** : moitiés, quarts, tiers, deux tiers, agrandir, centrer, avec les raccourcis de Rectangle.
- **Déplacer / redimensionner à la souris** : maintiens `⌃⌘` et bouge la souris pour déplacer la fenêtre sous le pointeur, sans cliquer. Avec `⌃⌘⇧`, elle est redimensionnée depuis le coin le plus proche.
- **Dispositions** : enregistre la position de toutes tes fenêtres, puis restaure-la en un raccourci (`⌃⌥⌘1` à `⌃⌥⌘9`). Tu peux aussi l'appliquer sur un autre écran, l'exporter ou l'importer en JSON.
- **Multi-écrans** : une grille par écran, `⇥` pour passer de l'un à l'autre, envoi vers l'écran suivant ou précédent.
- **Réglages** façon Réglages Système (barre latérale) : sélecteur de grille à survoler, aperçu de la marge, gestes à la souris, raccourcis affichés en touches de clavier, gestion des dispositions avec vignettes.

La grille s'affiche sur un fond flouté, avec un fondu à l'ouverture. La sélection s'anime et affiche l'icône de l'app, ses dimensions et la position actuelle de la fenêtre en pointillés. Les écrans inactifs indiquent leur nom.

## Installation

1. Télécharge `Corral-<version>.dmg` dans les [Releases](https://github.com/Romain-Genin/Corral/releases).
2. Ouvre-le et glisse **Corral** sur le dossier **Applications**.
3. Premier lancement : l'app n'étant pas notarisée par Apple, macOS la bloque une fois. Ouvre Réglages Système → Confidentialité et sécurité, puis clique sur « Ouvrir quand même » en bas de la page. Variante dans le Terminal : `xattr -dr com.apple.quarantine /Applications/Corral.app`.

## Compiler depuis les sources

Prérequis : macOS 13 ou plus récent, et les outils en ligne de commande (`xcode-select --install`). Xcode complet n'est pas nécessaire.

```bash
cd Corral
chmod +x build.sh
./build.sh --install      # compile, copie dans /Applications et lance
```

Autres options : `./build.sh` (compile seulement, dans `build/Corral.app`), `./build.sh --universal` (binaire Apple Silicon + Intel) et `./build.sh --dmg` (crée aussi le DMG à glisser-déposer ; `brew install create-dmg` pour la mise en page avec fond et flèche).

**Autorisation Accessibilité** : au premier lancement, macOS la demande. Va dans Réglages Système → Confidentialité et sécurité → Accessibilité et active **Corral**. Sans elle, l'app ne peut pas déplacer les fenêtres des autres applications.

> L'app est signée « ad hoc » (sans compte développeur). Chaque recompilation change sa signature, donc `--install` réinitialise l'autorisation et il faut la réactiver une fois. Si une ancienne entrée Corral traîne dans la liste, supprime-la avec le bouton « − ».

## Utiliser la grille

| Action | Geste |
|---|---|
| Ouvrir / fermer | `⌃⌥L` (ou menu → Grille…) |
| Choisir une zone | cliquer-glisser sur les cases (un simple clic = une case) |
| Déplacer la sélection | `← ↑ ↓ →` |
| Agrandir / réduire | `⇧` + flèches |
| Valider | `↩`, `Espace` ou relâcher la souris |
| Autre écran | `⇥` / `⇧⇥` |
| Annuler | `Échap`, clic droit ou clic hors de la grille |

Le flou et la barre d'aide se désactivent dans Réglages → Général.

À l'ouverture, la sélection correspond déjà à la position actuelle de la fenêtre.

## Raccourcis par défaut

Tous sont modifiables dans Réglages → Raccourcis (clique sur le raccourci, puis tape la nouvelle combinaison).

| Action | Raccourci |
|---|---|
| Grille | `⌃⌥L` |
| Moitié gauche / droite / haute / basse | `⌃⌥←` `⌃⌥→` `⌃⌥↑` `⌃⌥↓` |
| Quarts (haut gauche, haut droit, bas gauche, bas droit) | `⌃⌥U` `⌃⌥I` `⌃⌥J` `⌃⌥K` |
| Tiers gauche / central / droit | `⌃⌥D` `⌃⌥F` `⌃⌥G` |
| Deux tiers gauche / droite | `⌃⌥E` `⌃⌥T` |
| Agrandir | `⌃⌥↩` |
| Centrer | `⌃⌥C` |
| Écran suivant / précédent | `⌃⌥⌘→` `⌃⌥⌘←` |
| Dispositions 1 à 9 | `⌃⌥⌘1` … `⌃⌥⌘9` |

Corral cohabite avec [Lucarne](https://github.com/Romain-Genin/Lucarne) : chaque app publie ses raccourcis et lit ceux de l'autre. Un raccourci déjà pris par Lucarne est refusé à l'enregistrement, un raccourci refusé par macOS (pris par une autre app) est signalé par une icône orange, et les touches maintenues en commun déclenchent un avertissement dans Réglages → Souris.

Les raccourcis utilisent la position physique des touches, donc ils fonctionnent aussi en AZERTY (les lettres choisies sont au même endroit qu'en QWERTY).

## Structure du code

```
Sources/Corral/
├── main.swift            point d'entrée (app « accessory », sans Dock)
├── AppDelegate.swift     icône et menu de la barre des menus, enregistrement des raccourcis
├── Icons.swift           icônes dessinées en code (mini-schémas des positions, barre des menus)
├── Dialogs.swift         boîtes de dialogue et actions sur les dispositions
├── Sibling.swift         coopération avec Lucarne (raccourcis, touches maintenues)
├── Accessibility.swift   ManagedWindow : lecture et déplacement des fenêtres via AXUIElement
├── Geometry.swift        conversions de coordonnées Cocoa ↔ AX, calculs de grille
├── GridOverlay.swift     fenêtres plein écran + vue de la grille (souris et clavier)
├── WindowActions.swift   positions prédéfinies, centrer, écran suivant
├── ModifierDrag.swift    déplacement / redimensionnement avec les touches de modification
├── LayoutStore.swift     dispositions (capture, restauration, import/export JSON)
├── HotKeys.swift         raccourcis globaux (Carbon RegisterEventHotKey) + noms des touches
├── AppSettings.swift     réglages (UserDefaults) et liste des actions
└── SettingsView.swift    fenêtre de réglages (SwiftUI) et enregistreur de raccourcis
Resources/
├── Info.plist
└── AppIcon.icns
```

Les dispositions sont stockées dans `~/Library/Application Support/Corral/layouts.json`.

L'icône est générée par `Tools/make_icon.py` (Python + Pillow).

Pour éditer dans Xcode avec l'autocomplétion : File → Open… → le dossier `Corral` (grâce au `Package.swift`). Pour produire l'app finale, utilise `build.sh`.

## Limites connues

- Les fenêtres en plein écran natif et certaines fenêtres système ne peuvent pas être déplacées (limite de l'API d'accessibilité).
- Certaines apps imposent une taille minimale ou un pas de redimensionnement (Terminal, par exemple) : la fenêtre peut alors ne pas remplir exactement la zone.
- Une disposition retrouve les fenêtres par app, puis par titre, puis dans l'ordre. Les apps fermées au moment de la restauration sont ignorées.

## Publier une version

Le workflow `.github/workflows/release.yml` compile l'app sur un Mac de GitHub et joint le DMG à une release :

- `git tag v1.1.0 && git push origin v1.1.0` publie la release v1.1.0 (pense à mettre à jour `CFBundleShortVersionString` dans `Resources/Info.plist`) ;
- Actions → Release → *Run workflow* compile et joint le DMG au run ; en cochant **Publier**, la release est créée (version lue dans `Resources/Info.plist`), sans ligne de commande.

Chaque release contient aussi `Corral.dmg`, toujours accessible à la même adresse : `https://github.com/Romain-Genin/Corral/releases/latest/download/Corral.dmg`.

Avec un compte Apple Developer, ajoute les secrets décrits en tête du workflow : l'app est alors signée « Developer ID » et notarisée, macOS l'ouvre sans avertissement et garde les autorisations d'une version à l'autre.

## Confidentialité

Corral fonctionne entièrement sur ton Mac :

- aucune donnée n'est collectée, envoyée ni partagée, avec qui que ce soit, auteur compris ;
- aucune connexion réseau, aucune télémétrie, aucun compte ;
- les réglages restent dans les préférences macOS, les dispositions dans `~/Library/Application Support/Corral/`.

L'autorisation « Accessibilité » sert uniquement à déplacer et redimensionner les fenêtres des autres applications.

## Crédits

Développé par Romain Genin, avec l'aide de [Claude](https://claude.ai) (Anthropic).
