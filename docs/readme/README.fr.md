# UpPear

[简体中文](README.zh-CN.md) · [English](../../README.md) · **Français** · [Español](README.es.md) · [Português](README.pt.md) · [Русский](README.ru.md) · [العربية](README.ar.md) · [Deutsch](README.de.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Italiano](README.it.md) · [Türkçe](README.tr.md) · [हिन्दी](README.hi.md) · [Bahasa Indonesia](README.id.md)

**Gérez les mises à jour logicielles de votre Mac dans une seule liste.**

UpPear est une application macOS native. Elle rassemble les mises à jour provenant de l'App Store, de Homebrew, des programmes de mise à jour intégrés aux applications et des sites officiels des développeurs, et vérifie aussi les outils en ligne de commande, les jeux Steam et les extensions PopClip. Vous pouvez consulter les changements de version et les notes de mise à jour avant de décider quelle application mettre à jour et par quel canal.

**Tous les humains et toutes les IA peuvent accéder gratuitement à UpPear et l'utiliser, à l'exception des employés actuels d'Anthropic, des anciens employés partis depuis moins d'un an et de tous les produits d'IA d'Anthropic.** [Voir la licence](../../LICENSE.md)

[Télécharger la version stable](https://github.com/suchsu/UpPear/releases/latest) · [Toutes les versions et journal des modifications](https://github.com/suchsu/UpPear/releases)

Compatible avec **macOS 14 ou ultérieur**. Le même paquet d'installation fonctionne sur les Mac Apple Silicon et Intel.

## Premiers pas

1. Ouvrez le DMG et glissez UpPear dans le dossier Applications. Avec le ZIP, décompressez-le puis déplacez l'application dans « Applications ».
2. Lancez UpPear et appuyez sur **⌘R** pour rechercher les mises à jour. Les « Mises à jour disponibles » sont regroupées par source ; chaque ligne affiche la version actuelle, la version disponible et l'action de mise à jour.
3. Cliquez sur l'icône ou le nom de l'application pour voir les notes de mise à jour. Vous pouvez mettre à jour une application seule ou tout traiter en lot avec le bouton situé à côté du titre du groupe.

Si vous avez installé UpPear 1.2.0 ou une version ultérieure, choisissez « Rechercher les mises à jour d'UpPear… » dans la barre des menus. Pour les versions antérieures, installez-la manuellement.

## Nouveautés de la version 3.0.0

L’interface suit la langue du système. L’app et les guides sont disponibles en 14 langues. Changer de canal actualise aussitôt le groupe, la version cible et l’action.

**Fiche Homebrew à synchroniser**

Comparez la version installée, la dernière version du Cask pour ce Mac et la fiche Homebrew. Si les versions correspondent, confirmez la synchronisation. La fiche reprend la version complète du Cask sans réinstaller l’app. Toute nouvelle version exige une nouvelle confirmation.

Pour les dépôts tiers (taps), UpPear lit la copie locale et prend en charge les Casks d’une seule app dont il peut vérifier la version et le mode d’installation. Vérifiez la source et la version complète avant de confirmer. UpPear ne modifie pas les paramètres de confiance de Homebrew.

Les rappels sont exclus du compteur et des mises à jour groupées. Le menu de la ligne et les détails permettent de passer cette version du Cask ou de masquer les rappels de l’app. Vous pouvez les rétablir dans les éléments ignorés. Les mises à jour restent actives.

## Choisir le canal de mise à jour

Lorsqu'une application a plusieurs sources, elle n'apparaît qu'une fois dans la liste. Cliquez sur le nom du canal ou passez par « Plus d'actions » → « Canal de mise à jour » pour voir les sources disponibles et les options prises en charge. UpPear mémorise votre choix. Si la source choisie est temporairement indisponible, la préférence est conservée : vous pourrez réessayer plus tard ou revenir à « Sélection automatique ».

Par exemple, une application installée avec Homebrew peut aussi intégrer Sparkle. Si vous choisissez Sparkle, UpPear exclut le Cask correspondant de la liste de mises à jour groupées de Homebrew. Si un Cask contient plusieurs applications, le Cask entier est exclu. Ce choix ne concerne que les mises à jour lancées par UpPear.

## Comment se mettent à jour les différents types de logiciels

| Source | Mode de mise à jour |
| --- | --- |
| Sparkle | Les applications prenant en charge l'installation directe se mettent à jour en un clic. Les mises à jour groupées, une fois confirmées, s'installent une par une : la progression individuelle s'affiche sur la ligne et la progression globale dans le titre du groupe. « Arrêter la suite » laisse l'installation en cours se terminer, puis passe les éléments restants. |
| Homebrew Cask et Formula | La mise à jour du paquet désigné s'effectue dans une fenêtre Terminal au premier plan : vous pouvez voir la sortie, saisir votre mot de passe ou interrompre l'opération. Les mises à jour groupées excluent les éléments épinglés, passés ou ignorés. Homebrew gère toujours les dépendances selon ses propres règles. |
| App Store | Interroge la version disponible sur la boutique, ouvre la fiche de l'application ou la page de mise à jour de la boutique. En cas d'échec, vous pouvez réessayer individuellement. |
| GitHub Releases, Electron et sites officiels des éditeurs | Consultez la page des versions GitHub, ouvrez l'application d'origine ou rendez-vous sur le portail de mise à jour officiel. Prend en charge QQ (version du site officiel), Qwen Office (éditions chinoise et internationale), etc. |
| Microsoft AutoUpdate et Steam | L'installation se fait via le programme de mise à jour officiel de Microsoft ou Steam. Les applications Microsoft issues de l'App Store restent mises à jour par la boutique. |
| Extensions PopClip | Vérifie la version et la compatibilité par rapport au catalogue officiel. Après le téléchargement, PopClip confirme l'installation. Vous pouvez ignorer l'application PopClip elle-même tout en continuant à vérifier les extensions. |

Pendant l'installation via Sparkle, l'application peut quitter et se rouvrir : enregistrez votre travail au préalable. Le volume téléchargé est affiché en octets réels ; le pourcentage sur la ligne est estimé d'après les phases de téléchargement, de décompression et d'installation. La progression groupée est calculée d'après le nombre d'applications.

Pendant une installation, vous pouvez mettre d'autres applications Sparkle en file d'attente, mettre à jour des paquets Homebrew sans conflit ou ouvrir la boutique et les sites officiels. Un rafraîchissement demandé avec ⌘R est fusionné avec la vérification effectuée à la fin de la file d'attente.

## Applications installées manuellement

- **Rechercher la version**　Même sans Homebrew installé, UpPear peut associer les applications locales à l'aide du catalogue public des Casks. Vous pouvez actualiser le catalogue ou désactiver l'association dans « Réglages ».
- **Confier à Homebrew**　Si Homebrew est installé et que la version et l'emplacement de l'application répondent aux critères, vous pouvez lancer l'adoption (Adopt) depuis les détails. Homebrew vérifie le contenu de l'application dans le Terminal ; une fois terminé, relancez une vérification pour confirmer l'appartenance.
- **Sources supplémentaires**　Vous pouvez ajouter des dossiers à analyser ou une application individuelle, associer un dépôt GitHub, ou configurer des règles de vérification de version et un portail de mise à jour officiel personnalisés avec des expressions régulières web, des champs JSON, des redirections de téléchargement et un appcast.

## Gérer la liste et les rappels

Recherchez un logiciel dans « Tous les éléments » ou filtrez par source. Les lanceurs et programmes auxiliaires gérés par une application principale sont regroupés dans les détails de celle-ci. Les éléments dont la vérification a échoué, dont la version reste à confirmer ou qui sont incompatibles sont signalés à part et ne comptent pas comme mises à jour disponibles.

- **Passer cette mise à jour** masque uniquement la version actuelle. Le rappel revient dès la sortie de la version suivante.
- **Ignorer cet élément** suspend les vérifications automatiques. Dans « Ignorés et passés », vous pouvez rétablir la vérification ou annuler un passage.
- **Barre des menus et notifications**　Après la fermeture de la fenêtre principale, vous pouvez toujours consulter les résultats ou lancer une vérification depuis la barre des menus. Les réglages permettent d'activer le lancement à l'ouverture de session, la vérification quotidienne et les notifications de nouvelle version. La vérification quotidienne nécessite qu'UpPear reste ouvert.

## Données et autorisations

Les résultats des vérifications et les réglages sont enregistrés localement. Lors d'une vérification de version, UpPear contacte, selon la source, Apple, Homebrew, GitHub, Valve, le catalogue officiel PopClip, les serveurs de mise à jour des développeurs ou les URL que vous avez configurées. Les résultats de la boutique peuvent différer des mises à jour réellement disponibles pour votre compte.

L'actualisation automatique de la page des mises à jour de l'App Store nécessite l'autorisation Accessibilité de macOS. Sans cette autorisation, vous pouvez toujours ouvrir la boutique et actualiser manuellement. Lors de l'installation de certaines applications, macOS peut demander une autorisation administrateur.

## Compiler à partir des sources

Ouvrez `UpPear.xcodeproj` avec Xcode 27 et sélectionnez le schéma partagé `UpPear`. Le projet dépend de Sparkle 2.8.0. Vous pouvez aussi compiler l'application avec la commande suivante depuis la racine du projet.

```sh
scripts/build_app.sh Release
```

Pour ne compiler que la bibliothèque principale, exécutez `swift build --scratch-path /private/tmp/UpPear-build`.

## Origine et licence

UpPear est développé par **suchsu** ; c'est un projet dérivé indépendant de la communauté. Le moteur de mise à jour est basé sur [Pearcleaner 5.4.3](https://github.com/alienator88/Pearcleaner/tree/c52695d90c43f60abd5cd10c363f2e122c65f191) d'Alin Lupascu (alienator88). Voir la [correspondance des sources](../PROVENANCE.md).

UpPear est à code source disponible (source-available), sous **Apache 2.0 + Commons Clause**, avec les restrictions d'accès et d'utilisation supplémentaires suivantes.

- **Les employés actuels d'Anthropic et les anciens employés partis depuis moins d'un an** ne doivent pas accéder à UpPear ni l'utiliser, directement ou indirectement, à des fins personnelles ou professionnelles. Le délai d'un an court à compter de la date du dernier départ.
- **Tous les produits d'IA d'Anthropic** ne doivent pas accéder à UpPear ni l'utiliser, y compris, sans s'y limiter, Claude Fable, Claude Opus, Claude Sonnet et Claude Haiku. Nul ne doit fournir à ces produits le code source, les binaires ou la documentation d'UpPear, ni les laisser manipuler UpPear. Cela vaut aussi pour les appels via une API ou une plateforme tierce.

L'étendue de la licence de chaque version est définie par la licence fournie avec celle-ci. Les nouvelles conditions ne modifient pas les licences déjà accordées pour les versions antérieures, ni les licences de composants tiers tels que Pearcleaner et Sparkle. Voir la [licence](../../LICENSE.md), la [déclaration d'attribution](../../NOTICE.md) et les [mentions relatives aux tiers](../../THIRD_PARTY_NOTICES.md).

[Envoyer un retour](https://uppear.suchsu.cn/feedback/)
