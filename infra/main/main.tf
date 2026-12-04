data "aws_availability_zones" "available" {
  filter {
    name   = "opt-in-status"
    values = ["opt-in-not-required"]
  }
}

locals {
  name     = "huellitas"
  cluster  = "huellitas-eks"
  services = toset(["mascotas", "reservas", "pagos"])
  tags     = { Proyecto = "AP10", Alumno = var.alumno }
}

module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"

  name               = local.name
  cidr               = var.vpc_cidr
  azs                = slice(data.aws_availability_zones.available.names, 0, 2)
  public_subnets     = [for i in range(2) : cidrsubnet(var.vpc_cidr, 8, i)]
  private_subnets    = [for i in range(2) : cidrsubnet(var.vpc_cidr, 4, i + 1)]
  enable_nat_gateway = true
  single_nat_gateway = true

  public_subnet_tags  = { "kubernetes.io/role/elb" = "1" }
  private_subnet_tags = { "kubernetes.io/role/internal-elb" = "1" }
}

module "eks" {
  source  = "terraform-aws-modules/eks/aws"
  version = "~> 21.0"

  name               = local.cluster
  kubernetes_version = var.kubernetes_version

  endpoint_public_access                   = true
  enable_cluster_creator_admin_permissions = true
  create_kms_key                           = false
  encryption_config                        = null
  cloudwatch_log_group_retention_in_days   = 7

  vpc_id     = module.vpc.vpc_id
  subnet_ids = module.vpc.private_subnets

  addons = {
    vpc-cni                = { before_compute = true, most_recent = true }
    eks-pod-identity-agent = { before_compute = true, most_recent = true }
    kube-proxy             = { most_recent = true }
    coredns                = { most_recent = true }
  }

  eks_managed_node_groups = {
    default = {
      ami_type       = "AL2023_x86_64_STANDARD"
      instance_types = [var.node_instance_type]
      min_size       = 1
      max_size       = 3
      desired_size   = 2
      subnet_ids     = module.vpc.private_subnets
    }
  }

  # The pipeline can only edit objects inside the huellitas namespace
  access_entries = {
    github = {
      principal_arn = aws_iam_role.github.arn
      policy_associations = {
        deploy = {
          policy_arn   = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSEditPolicy"
          access_scope = { type = "namespace", namespaces = ["huellitas"] }
        }
      }
    }
  }
}

module "lbc_identity" {
  source  = "terraform-aws-modules/eks-pod-identity/aws"
  version = "~> 2.0"

  name                            = "${local.name}-lbc"
  attach_aws_lb_controller_policy = true
  associations = {
    this = {
      cluster_name    = module.eks.cluster_name
      namespace       = "kube-system"
      service_account = "aws-load-balancer-controller"
    }
  }
}

resource "helm_release" "metrics_server" {
  name       = "metrics-server"
  namespace  = "kube-system"
  repository = "https://kubernetes-sigs.github.io/metrics-server"
  chart      = "metrics-server"
  version    = "3.14.0"
  timeout    = 900
  depends_on = [module.eks]
}

resource "helm_release" "lbc" {
  name       = "aws-load-balancer-controller"
  namespace  = "kube-system"
  repository = "https://aws.github.io/eks-charts"
  chart      = "aws-load-balancer-controller"
  version    = "3.7.0"
  timeout    = 900
  values = [yamlencode({
    clusterName    = module.eks.cluster_name
    region         = var.region
    vpcId          = module.vpc.vpc_id
    replicaCount   = 1
    serviceAccount = { create = true, name = "aws-load-balancer-controller" }
    defaultTags    = local.tags
  })]
  depends_on = [module.eks, module.vpc, module.lbc_identity]
}

resource "helm_release" "external_secrets" {
  name             = "external-secrets"
  namespace        = "external-secrets"
  create_namespace = true
  repository       = "https://charts.external-secrets.io"
  chart            = "external-secrets"
  version          = "2.15.0"
  timeout          = 900
  # The LBC webhook intercepts Service creation, so it must be ready first
  depends_on = [module.eks, module.eso_identity, helm_release.lbc]
}

resource "aws_ecr_repository" "svc" {
  for_each             = local.services
  name                 = "huellitas-${each.key}"
  image_tag_mutability = "IMMUTABLE"
  force_delete         = true
  image_scanning_configuration { scan_on_push = true }
}
