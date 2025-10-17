"""
Node Manager - Core logic for managing blockchain nodes
"""

import asyncio
import uuid
from datetime import datetime
from typing import Dict, List, Optional

import structlog
from kubernetes import client
from kubernetes.client.rest import ApiException

from models import NodeDeployment, NodeStatus, DeploymentRequest
from node_templates import get_node_template

logger = structlog.get_logger(__name__)


class NodeManager:
    """Manages blockchain node deployments on Kubernetes"""
    
    def __init__(self):
        self.k8s_apps_v1 = client.AppsV1Api()
        self.k8s_core_v1 = client.CoreV1Api()
        self.namespace = "blockchain-infra"
        self.deployments: Dict[str, NodeDeployment] = {}
    
    async def create_deployment(self, request: DeploymentRequest) -> NodeDeployment:
        """Create a new node deployment"""
        deployment_id = str(uuid.uuid4())
        
        deployment = NodeDeployment(
            deployment_id=deployment_id,
            network=request.network,
            node_type=request.node_type,
            cloud_provider=request.cloud_provider,
            region=request.region,
            status="pending",
            created_at=datetime.utcnow(),
            config=request.config or {}
        )
        
        self.deployments[deployment_id] = deployment
        
        logger.info(
            "Created deployment",
            deployment_id=deployment_id,
            network=request.network,
            node_type=request.node_type
        )
        
        return deployment
    
    async def deploy_node(self, deployment_id: str):
        """Deploy blockchain node to Kubernetes"""
        deployment = self.deployments.get(deployment_id)
        if not deployment:
            raise ValueError(f"Deployment {deployment_id} not found")
        
        try:
            deployment.status = "deploying"
            
            # Get node template
            template = get_node_template(
                deployment.network,
                deployment.node_type,
                deployment.config
            )
            
            # Create Kubernetes deployment
            k8s_deployment = client.V1Deployment(
                api_version="apps/v1",
                kind="Deployment",
                metadata=client.V1ObjectMeta(
                    name=f"{deployment.network}-node-{deployment_id[:8]}",
                    namespace=self.namespace,
                    labels={
                        "app": f"{deployment.network}-node",
                        "deployment-id": deployment_id,
                        "network": deployment.network,
                        "node-type": deployment.node_type
                    }
                ),
                spec=client.V1DeploymentSpec(
                    replicas=1,
                    selector=client.V1LabelSelector(
                        match_labels={
                            "app": f"{deployment.network}-node",
                            "deployment-id": deployment_id
                        }
                    ),
                    template=client.V1PodTemplateSpec(
                        metadata=client.V1ObjectMeta(
                            labels={
                                "app": f"{deployment.network}-node",
                                "deployment-id": deployment_id,
                                "network": deployment.network,
                                "node-type": deployment.node_type
                            }
                        ),
                        spec=template
                    )
                )
            )
            
            # Deploy to Kubernetes
            await asyncio.to_thread(
                self.k8s_apps_v1.create_namespaced_deployment,
                namespace=self.namespace,
                body=k8s_deployment
            )
            
            # Create service
            service = client.V1Service(
                api_version="v1",
                kind="Service",
                metadata=client.V1ObjectMeta(
                    name=f"{deployment.network}-node-{deployment_id[:8]}",
                    namespace=self.namespace,
                    labels={
                        "app": f"{deployment.network}-node",
                        "deployment-id": deployment_id
                    }
                ),
                spec=client.V1ServiceSpec(
                    selector={
                        "app": f"{deployment.network}-node",
                        "deployment-id": deployment_id
                    },
                    ports=template.containers[0].ports,
                    type="ClusterIP"
                )
            )
            
            await asyncio.to_thread(
                self.k8s_core_v1.create_namespaced_service,
                namespace=self.namespace,
                body=service
            )
            
            deployment.status = "running"
            deployment.updated_at = datetime.utcnow()
            
            logger.info(
                "Successfully deployed node",
                deployment_id=deployment_id,
                network=deployment.network
            )
            
        except ApiException as e:
            deployment.status = "failed"
            deployment.error_message = str(e)
            deployment.updated_at = datetime.utcnow()
            
            logger.error(
                "Failed to deploy node",
                deployment_id=deployment_id,
                error=str(e),
                exc_info=True
            )
            raise
        
        except Exception as e:
            deployment.status = "failed"
            deployment.error_message = str(e)
            deployment.updated_at = datetime.utcnow()
            
            logger.error(
                "Unexpected error during deployment",
                deployment_id=deployment_id,
                error=str(e),
                exc_info=True
            )
            raise
    
    async def get_deployment_status(self, deployment_id: str) -> NodeStatus:
        """Get deployment status"""
        deployment = self.deployments.get(deployment_id)
        if not deployment:
            raise ValueError(f"Deployment {deployment_id} not found")
        
        # Get Kubernetes deployment status
        try:
            k8s_deployment = await asyncio.to_thread(
                self.k8s_apps_v1.read_namespaced_deployment,
                name=f"{deployment.network}-node-{deployment_id[:8]}",
                namespace=self.namespace
            )
            
            # Update status based on Kubernetes deployment
            if k8s_deployment.status.ready_replicas:
                deployment.status = "running"
            elif k8s_deployment.status.replicas:
                deployment.status = "starting"
            else:
                deployment.status = "pending"
                
        except ApiException:
            # Deployment doesn't exist in Kubernetes
            if deployment.status not in ["failed", "terminated"]:
                deployment.status = "not_found"
        
        return NodeStatus(
            deployment_id=deployment_id,
            network=deployment.network,
            node_type=deployment.node_type,
            status=deployment.status,
            created_at=deployment.created_at,
            updated_at=deployment.updated_at,
            error_message=deployment.error_message
        )
    
    async def delete_node(self, deployment_id: str):
        """Delete blockchain node"""
        deployment = self.deployments.get(deployment_id)
        if not deployment:
            raise ValueError(f"Deployment {deployment_id} not found")
        
        try:
            deployment.status = "terminating"
            
            # Delete Kubernetes deployment
            await asyncio.to_thread(
                self.k8s_apps_v1.delete_namespaced_deployment,
                name=f"{deployment.network}-node-{deployment_id[:8]}",
                namespace=self.namespace
            )
            
            # Delete service
            await asyncio.to_thread(
                self.k8s_core_v1.delete_namespaced_service,
                name=f"{deployment.network}-node-{deployment_id[:8]}",
                namespace=self.namespace
            )
            
            deployment.status = "terminated"
            deployment.updated_at = datetime.utcnow()
            
            logger.info("Successfully deleted node", deployment_id=deployment_id)
            
        except ApiException as e:
            logger.error("Failed to delete node", deployment_id=deployment_id, error=str(e))
            raise
    
    async def list_deployments(self) -> List[NodeStatus]:
        """List all deployments"""
        statuses = []
        for deployment_id in self.deployments:
            try:
                status = await self.get_deployment_status(deployment_id)
                statuses.append(status)
            except Exception as e:
                logger.error("Failed to get status", deployment_id=deployment_id, error=str(e))
        
        return statuses
    
    async def scale_deployment(self, deployment_id: str, replicas: int):
        """Scale deployment"""
        deployment = self.deployments.get(deployment_id)
        if not deployment:
            raise ValueError(f"Deployment {deployment_id} not found")
        
        try:
            # Scale Kubernetes deployment
            await asyncio.to_thread(
                self.k8s_apps_v1.patch_namespaced_deployment_scale,
                name=f"{deployment.network}-node-{deployment_id[:8]}",
                namespace=self.namespace,
                body={"spec": {"replicas": replicas}}
            )
            
            logger.info(
                "Successfully scaled deployment",
                deployment_id=deployment_id,
                replicas=replicas
            )
            
        except ApiException as e:
            logger.error("Failed to scale deployment", deployment_id=deployment_id, error=str(e))
            raise