"""
Node Orchestrator Service
Manages blockchain node lifecycle using Kubernetes
"""

import asyncio
import logging
from contextlib import asynccontextmanager
from typing import Dict, Any, List

from fastapi import FastAPI, HTTPException, BackgroundTasks
import structlog
from kubernetes import client, config
from kubernetes.client.rest import ApiException

from config import Settings, get_settings
from models import NodeDeployment, NodeStatus, DeploymentRequest
from node_manager import NodeManager
from telemetry import setup_telemetry

# Configure structured logging
structlog.configure(
    processors=[
        structlog.stdlib.filter_by_level,
        structlog.stdlib.add_logger_name,
        structlog.stdlib.add_log_level,
        structlog.stdlib.PositionalArgumentsFormatter(),
        structlog.processors.TimeStamper(fmt="iso"),
        structlog.processors.StackInfoRenderer(),
        structlog.processors.format_exc_info,
        structlog.processors.UnicodeDecoder(),
        structlog.processors.JSONRenderer()
    ],
    context_class=dict,
    logger_factory=structlog.stdlib.LoggerFactory(),
    wrapper_class=structlog.stdlib.BoundLogger,
    cache_logger_on_first_use=True,
)

logger = structlog.get_logger(__name__)


@asynccontextmanager
async def lifespan(app: FastAPI):
    """Application lifespan manager"""
    logger.info("Starting Node Orchestrator Service")
    
    # Initialize telemetry
    setup_telemetry()
    
    # Initialize Kubernetes client
    try:
        config.load_incluster_config()
        logger.info("Loaded in-cluster Kubernetes configuration")
    except config.ConfigException:
        try:
            config.load_kube_config()
            logger.info("Loaded local Kubernetes configuration")
        except config.ConfigException:
            logger.error("Failed to load Kubernetes configuration")
            raise
    
    # Initialize node manager
    app.state.node_manager = NodeManager()
    
    logger.info("Node Orchestrator startup complete")
    yield
    
    logger.info("Shutting down Node Orchestrator")


# Create FastAPI application
app = FastAPI(
    title="Node Orchestrator Service",
    description="Manages blockchain node lifecycle using Kubernetes",
    version="1.0.0",
    lifespan=lifespan
)

settings = get_settings()


@app.get("/health")
async def health_check():
    """Health check endpoint"""
    return {
        "status": "healthy",
        "service": "node-orchestrator",
        "version": "1.0.0"
    }


@app.post("/nodes/deploy", response_model=Dict[str, Any])
async def deploy_node(
    deployment_request: DeploymentRequest,
    background_tasks: BackgroundTasks
):
    """Deploy a new blockchain node"""
    logger.info(
        "Received node deployment request",
        network=deployment_request.network,
        node_type=deployment_request.node_type,
        cloud_provider=deployment_request.cloud_provider
    )
    
    try:
        # Create deployment
        deployment = await app.state.node_manager.create_deployment(deployment_request)
        
        # Start deployment in background
        background_tasks.add_task(
            app.state.node_manager.deploy_node,
            deployment.deployment_id
        )
        
        return {
            "deployment_id": deployment.deployment_id,
            "status": "initiated",
            "message": "Node deployment started"
        }
        
    except Exception as e:
        logger.error("Failed to deploy node", error=str(e), exc_info=True)
        raise HTTPException(status_code=500, detail=f"Deployment failed: {str(e)}")


@app.get("/nodes/{deployment_id}/status", response_model=NodeStatus)
async def get_node_status(deployment_id: str):
    """Get node deployment status"""
    try:
        status = await app.state.node_manager.get_deployment_status(deployment_id)
        return status
    except Exception as e:
        logger.error("Failed to get node status", deployment_id=deployment_id, error=str(e))
        raise HTTPException(status_code=404, detail="Deployment not found")


@app.delete("/nodes/{deployment_id}")
async def delete_node(deployment_id: str, background_tasks: BackgroundTasks):
    """Delete a blockchain node"""
    logger.info("Received node deletion request", deployment_id=deployment_id)
    
    try:
        # Start deletion in background
        background_tasks.add_task(
            app.state.node_manager.delete_node,
            deployment_id
        )
        
        return {
            "deployment_id": deployment_id,
            "status": "deletion_initiated",
            "message": "Node deletion started"
        }
        
    except Exception as e:
        logger.error("Failed to delete node", deployment_id=deployment_id, error=str(e))
        raise HTTPException(status_code=500, detail=f"Deletion failed: {str(e)}")


@app.get("/nodes", response_model=List[NodeStatus])
async def list_nodes():
    """List all deployed nodes"""
    try:
        nodes = await app.state.node_manager.list_deployments()
        return nodes
    except Exception as e:
        logger.error("Failed to list nodes", error=str(e))
        raise HTTPException(status_code=500, detail="Failed to list nodes")


@app.post("/nodes/{deployment_id}/scale")
async def scale_node(deployment_id: str, replicas: int):
    """Scale node deployment"""
    logger.info("Scaling node deployment", deployment_id=deployment_id, replicas=replicas)
    
    try:
        await app.state.node_manager.scale_deployment(deployment_id, replicas)
        return {
            "deployment_id": deployment_id,
            "replicas": replicas,
            "status": "scaling_initiated"
        }
    except Exception as e:
        logger.error("Failed to scale node", deployment_id=deployment_id, error=str(e))
        raise HTTPException(status_code=500, detail=f"Scaling failed: {str(e)}")


if __name__ == "__main__":
    import uvicorn
    
    uvicorn.run(
        "main:app",
        host="0.0.0.0",
        port=8001,
        reload=True
    )