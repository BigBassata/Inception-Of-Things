# Bonus : GitLab local sur K3d

Ce dossier contient les fichiers du bonus : faire fonctionner une instance GitLab
locale dans le cluster K3d, avec PostgreSQL, Valkey et Garage comme services
de support.

## Architecture

```text
K3d / K3s (cluster staging)
└── namespace gitlab
    ├── GitLab (chart Helm)
    ├── PostgreSQL (CloudNativePG)
    ├── Valkey
    └── Garage (stockage objet compatible S3)
```

- **PostgreSQL** stocke les données relationnelles de GitLab.
- **Valkey** fournit le service de cache et de files d’attente attendu par le
  chart GitLab à la place de Redis.
- **Garage** fournit le stockage objet utilisé notamment pour les artefacts,
  les fichiers LFS, les uploads et les packages.
- **Helm** installe les charts Kubernetes de Valkey, Garage et GitLab.

## Prérequis

Le cluster K3d `staging` doit déjà exister et être accessible avec `kubectl`.
Docker, K3d, `kubectl`, `curl` et `openssl` doivent être installés. Le script
`install.sh` de ce dossier installe **Helm uniquement** ; il ne crée pas le
cluster et n’installe pas Docker, K3d ni `kubectl`.

Le script principal utilise également le chart officiel GitLab et le contrôleur
CloudNativePG. Une connexion Internet est nécessaire pour télécharger les
charts, images et manifests.

## Installation

Depuis la racine du dépôt :

```bash
./bonus/scripts/install.sh
```

Cette étape télécharge et installe Helm. Ensuite, en s’assurant que le cluster
`staging` est démarré :

```bash
./bonus/scripts/create-cluster.sh
```

Le script de déploiement :

1. configure le port `80` sur le load balancer K3d ;
2. crée le namespace `gitlab` ;
3. installe CloudNativePG, puis crée le cluster PostgreSQL décrit dans
   `confs/postgres.yaml` ;
4. crée le secret d’authentification de Valkey et installe Valkey ;
5. installe Garage, initialise son layout, ses buckets et la clé utilisée par
   GitLab ;
6. installe le chart GitLab avec `confs/value.yaml`.

Les scripts attendent que les composants requis deviennent prêts. Le premier
démarrage peut prendre plusieurs minutes.

## Fichiers

- `scripts/install.sh` : installe Helm.
- `scripts/create-cluster.sh` : déploie les dépendances et GitLab dans le
  cluster K3d existant.
- `confs/postgres.yaml` : définit le cluster PostgreSQL CloudNativePG et sa
  base `gitlabhq_production`.
- `confs/value.yaml` : configure le chart GitLab, ses dépendances, le domaine
  local et les fonctionnalités désactivées pour limiter l’utilisation des
  ressources.
- `confs/argocd-gitlab.yaml` : manifeste Argo CD pour déployer les manifests de
  l’application.

## Vérification

Vérifier l’état des ressources :

```bash
kubectl get pods -n gitlab
kubectl get services -n gitlab
kubectl get ingress -n gitlab
kubectl get clusters.postgresql.cnpg.io -n gitlab
```

Pour suivre un démarrage ou diagnostiquer un composant :

```bash
kubectl describe pod -n gitlab <nom-du-pod>
kubectl logs -n gitlab <nom-du-pod>
```

Le nom d’hôte configuré par défaut est `localhost` et TLS est désactivé dans
`confs/value.yaml`. L’accès dépend donc du routage du port 80 du load balancer
K3d vers la machine hôte et de la configuration de l’Ingress.

## Argo CD et le dépôt Git

Le manifeste `confs/argocd-gitlab.yaml` configure actuellement une source GitHub
(`BigBassata/Inception-Of-Things`) et le chemin `p3/manifests`. Pour que
l’application de la partie 3 soit réellement récupérée depuis GitLab, il faut
adapter `repoURL` à l’URL du dépôt GitLab et vérifier que le serveur Argo CD
peut joindre cette URL. Le fait d’installer GitLab localement ne modifie pas
automatiquement la source Git de l’application.

## Scripts amont GitLab Charts

Les scripts suivants sont ceux du dépôt officiel GitLab Charts, dans ses
helpers CI. Ils servent de références pour comparer les étapes d’initialisation
des services ; le script de ce projet les reconfigure pour le cluster local.

- [Garage — `garage.sh`](https://gitlab.com/gitlab-org/charts/gitlab/-/blob/master/scripts/ci/lib/garage.sh?ref_type=heads)
- [Valkey — `valkey.sh`](https://gitlab.com/gitlab-org/charts/gitlab/-/blob/master/scripts/ci/lib/valkey.sh?ref_type=heads)
- [PostgreSQL / CloudNativePG — `cloudnativepg.sh`](https://gitlab.com/gitlab-org/charts/gitlab/-/blob/master/scripts/ci/lib/cloudnativepg.sh?ref_type=heads)
