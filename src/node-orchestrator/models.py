"""
Data models for Node Orchestrator
"""

from datetime import datetime
from typing import Dict, Any, Optional
from enum import Enum

from pydantic import BaseModel, Field


class NetworkType(str, Enum):
    """Supported blockchain networks"""
    BITCOIN = "bitcoin"
    ETHEREUM = "ethereum"
    SOLANA = "solana"


class NodeType(str, Enum):
    """Supported node types"""
    FULL_NODE = "full_node"
    VALIDATOR = "validator"
    RPC_NODE = "rpc_node"
    ARCHIVE_NODE = "archive_node"


class CloudProvider(str, Enum):
    """Supported cloud providers"""
    AWS = "aws"
    GCP = "gcp"
    AZURE = "azure"
    OPENSTACK = "openstack"


class DeploymentStatus(str, Enum):
    """Deployment status values"""
    PENDING = "pending"
    DEPLOYING = "deploying"
    RUNNING = "running"
    STARTING = "starting"
    FAILED = "failed"
    TERMINATING = "terminating"
    TERMINATED = "terminated"
    NOT_FOUND = "not_found"


class DeploymentRequest(BaseModel):
    """Request model for node deployment"""
    network: NetworkType
    node_type: NodeType
    cloud_provider: CloudProvider
    region: str
    config: Optional[Dict[str, Any]] = Field(default_factory=dict)
    
    class Config:
        json_encoders = {
            datetime: lambda v: v.isoformat()
        }


class NodeDeployment(BaseModel):
    """Internal model for node deployment"""
    deployment_id: str
    network: NetworkType
    node_type: NodeType
    cloud_provider: CloudProvider
    region: str
    status: DeploymentStatus
    created_at: datetime
    updated_at: Optional[datetime] = None
    error_message: Optional[str] = None
    config: Dict[str, Any] = Field(default_factory=dict)
    
    class Config:
        json_encoders = {
            datetime: lambda v: v.isoformat()
        }


class NodeStatus(BaseModel):
    """Response model for node status"""
    deployment_id: str
    network: NetworkType
    node_type: NodeType
    status: DeploymentStatus
    created_at: datetime
    updated_at: Optional[datetime] = None
    error_message: Optional[str] = None
    
    class Config:
        json_encoders = {
            datetime: lambda v: v.isoformat()
        }


class NodeMetrics(BaseModel):
    """Node performance metrics"""
    deployment_id: str
    timestamp: datetime
    cpu_usage: float
    memory_usage: float
    disk_usage: float
    network_io: Dict[str, float]
    sync_status: Dict[str, Any]
    peer_count: int
    
    class Config:
        json_encoders = {
            datetime: lambda v: v.isoformat()
        }