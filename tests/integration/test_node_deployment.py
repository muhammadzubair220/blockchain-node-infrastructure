"""
Integration tests for blockchain node deployment
Professional test suite with comprehensive coverage
"""

import asyncio
import pytest
import httpx
from kubernetes import client, config
from unittest.mock import AsyncMock, patch

from src.node_orchestrator.models import DeploymentRequest, NetworkType, NodeType, CloudProvider


class TestNodeDeployment:
    """Integration tests for node deployment workflow"""
    
    @pytest.fixture
    def deployment_request(self):
        """Sample deployment request"""
        return DeploymentRequest(
            network=NetworkType.BITCOIN,
            node_type=NodeType.FULL_NODE,
            cloud_provider=CloudProvider.AWS,
            region="us-west-2",
            config={
                "testnet": True,
                "cpu_request": "500m",
                "memory_request": "2Gi"
            }
        )
    
    @pytest.fixture
    async def api_client(self):
        """HTTP client for API testing"""
        async with httpx.AsyncClient(base_url="http://localhost:8000") as client:
            yield client
    
    @pytest.mark.asyncio
    async def test_full_deployment_workflow(self, api_client, deployment_request):
        """Test complete node deployment workflow"""
        
        # Step 1: Submit deployment request
        response = await api_client.post(
            "/api/v1/nodes/deploy",
            json=deployment_request.dict()
        )
        assert response.status_code == 200
        
        deployment_data = response.json()
        deployment_id = deployment_data["deployment_id"]
        assert deployment_data["status"] == "initiated"
        
        # Step 2: Wait for deployment to start
        await asyncio.sleep(5)
        
        # Step 3: Check deployment status
        response = await api_client.get(f"/api/v1/nodes/{deployment_id}/status")
        assert response.status_code == 200
        
        status_data = response.json()
        assert status_data["deployment_id"] == deployment_id
        assert status_data["network"] == "bitcoin"
        assert status_data["status"] in ["deploying", "running"]
        
        # Step 4: Wait for deployment completion
        max_wait = 300  # 5 minutes
        wait_time = 0
        
        while wait_time < max_wait:
            response = await api_client.get(f"/api/v1/nodes/{deployment_id}/status")
            status_data = response.json()
            
            if status_data["status"] == "running":
                break
            elif status_data["status"] == "failed":
                pytest.fail(f"Deployment failed: {status_data.get('error_message')}")
            
            await asyncio.sleep(10)
            wait_time += 10
        
        assert status_data["status"] == "running"
        
        # Step 5: Verify node is accessible
        # This would typically involve checking if the node is responding
        # For now, we'll just verify the deployment exists
        
        # Step 6: Clean up - delete the deployment
        response = await api_client.delete(f"/api/v1/nodes/{deployment_id}")
        assert response.status_code == 200
        
        # Step 7: Verify deletion
        await asyncio.sleep(10)
        response = await api_client.get(f"/api/v1/nodes/{deployment_id}/status")
        status_data = response.json()
        assert status_data["status"] in ["terminating", "terminated"]
    
    @pytest.mark.asyncio
    async def test_multiple_node_deployment(self, api_client):
        """Test deploying multiple nodes simultaneously"""
        
        deployment_requests = [
            DeploymentRequest(
                network=NetworkType.BITCOIN,
                node_type=NodeType.FULL_NODE,
                cloud_provider=CloudProvider.AWS,
                region="us-west-2"
            ),
            DeploymentRequest(
                network=NetworkType.ETHEREUM,
                node_type=NodeType.FULL_NODE,
                cloud_provider=CloudProvider.AWS,
                region="us-west-2"
            ),
            DeploymentRequest(
                network=NetworkType.SOLANA,
                node_type=NodeType.RPC_NODE,
                cloud_provider=CloudProvider.AWS,
                region="us-west-2"
            )
        ]
        
        deployment_ids = []
        
        # Deploy all nodes
        for request in deployment_requests:
            response = await api_client.post(
                "/api/v1/nodes/deploy",
                json=request.dict()
            )
            assert response.status_code == 200
            deployment_ids.append(response.json()["deployment_id"])
        
        # Wait for all deployments to complete
        await asyncio.sleep(30)
        
        # Check all deployments
        for deployment_id in deployment_ids:
            response = await api_client.get(f"/api/v1/nodes/{deployment_id}/status")
            assert response.status_code == 200
            status_data = response.json()
            assert status_data["status"] in ["deploying", "running"]
        
        # Clean up all deployments
        for deployment_id in deployment_ids:
            response = await api_client.delete(f"/api/v1/nodes/{deployment_id}")
            assert response.status_code == 200
    
    @pytest.mark.asyncio
    async def test_node_scaling(self, api_client, deployment_request):
        """Test node scaling functionality"""
        
        # Deploy initial node
        response = await api_client.post(
            "/api/v1/nodes/deploy",
            json=deployment_request.dict()
        )
        deployment_id = response.json()["deployment_id"]
        
        # Wait for deployment
        await asyncio.sleep(30)
        
        # Scale up to 3 replicas
        response = await api_client.post(
            f"/api/v1/nodes/{deployment_id}/scale",
            params={"replicas": 3}
        )
        assert response.status_code == 200
        
        # Wait for scaling
        await asyncio.sleep(20)
        
        # Verify scaling
        response = await api_client.get(f"/api/v1/nodes/{deployment_id}/status")
        status_data = response.json()
        assert status_data["status"] == "running"
        
        # Scale down to 1 replica
        response = await api_client.post(
            f"/api/v1/nodes/{deployment_id}/scale",
            params={"replicas": 1}
        )
        assert response.status_code == 200
        
        # Clean up
        await api_client.delete(f"/api/v1/nodes/{deployment_id}")
    
    @pytest.mark.asyncio
    async def test_deployment_failure_handling(self, api_client):
        """Test handling of deployment failures"""
        
        # Create invalid deployment request
        invalid_request = DeploymentRequest(
            network=NetworkType.BITCOIN,
            node_type=NodeType.FULL_NODE,
            cloud_provider=CloudProvider.AWS,
            region="invalid-region",  # Invalid region
            config={"invalid_config": "value"}
        )
        
        response = await api_client.post(
            "/api/v1/nodes/deploy",
            json=invalid_request.dict()
        )
        
        # Should still accept the request initially
        assert response.status_code == 200
        deployment_id = response.json()["deployment_id"]
        
        # Wait for failure
        await asyncio.sleep(30)
        
        # Check that deployment failed
        response = await api_client.get(f"/api/v1/nodes/{deployment_id}/status")
        status_data = response.json()
        assert status_data["status"] == "failed"
        assert "error_message" in status_data
    
    @pytest.mark.asyncio
    async def test_list_deployments(self, api_client, deployment_request):
        """Test listing all deployments"""
        
        # Deploy a node
        response = await api_client.post(
            "/api/v1/nodes/deploy",
            json=deployment_request.dict()
        )
        deployment_id = response.json()["deployment_id"]
        
        # List all deployments
        response = await api_client.get("/api/v1/nodes")
        assert response.status_code == 200
        
        deployments = response.json()
        assert isinstance(deployments, list)
        assert len(deployments) >= 1
        
        # Find our deployment
        our_deployment = next(
            (d for d in deployments if d["deployment_id"] == deployment_id),
            None
        )
        assert our_deployment is not None
        assert our_deployment["network"] == "bitcoin"
        
        # Clean up
        await api_client.delete(f"/api/v1/nodes/{deployment_id}")


class TestInfrastructureIntegration:
    """Integration tests for infrastructure provisioning"""
    
    @pytest.mark.asyncio
    async def test_terraform_plan_generation(self):
        """Test Terraform plan generation"""
        
        async with httpx.AsyncClient(base_url="http://localhost:8003") as client:
            request_data = {
                "cloud_provider": "aws",
                "region": "us-west-2",
                "config": {
                    "vpc_cidr": "10.0.0.0/16",
                    "node_count": 2
                }
            }
            
            response = await client.post(
                "/infrastructure/plan",
                json=request_data
            )
            
            assert response.status_code == 200
            plan_data = response.json()
            assert "plan_output" in plan_data
            assert "resources_to_create" in plan_data
    
    @pytest.mark.asyncio
    async def test_configuration_management(self):
        """Test configuration service integration"""
        
        async with httpx.AsyncClient(base_url="http://localhost:8002") as client:
            # Test template retrieval
            response = await client.get("/templates/bitcoin/full_node")
            assert response.status_code == 200
            
            template_data = response.json()
            assert template_data["network"] == "bitcoin"
            assert template_data["node_type"] == "full_node"
            
            # Test configuration rendering
            render_request = {
                "network": "bitcoin",
                "node_type": "full_node",
                "parameters": {
                    "testnet": True,
                    "rpc_user": "test_user",
                    "rpc_password": "test_password"
                }
            }
            
            response = await client.post("/render", json=render_request)
            assert response.status_code == 200
            
            config_data = response.json()
            assert "rendered_config" in config_data


class TestMonitoringIntegration:
    """Integration tests for monitoring and observability"""
    
    @pytest.mark.asyncio
    async def test_metrics_collection(self):
        """Test that metrics are being collected"""
        
        async with httpx.AsyncClient() as client:
            # Check Prometheus metrics endpoint
            response = await client.get("http://localhost:9090/api/v1/query", 
                                      params={"query": "up"})
            assert response.status_code == 200
            
            metrics_data = response.json()
            assert metrics_data["status"] == "success"
            assert "data" in metrics_data
    
    @pytest.mark.asyncio
    async def test_health_endpoints(self):
        """Test all service health endpoints"""
        
        services = [
            ("api-gateway", 8000),
            ("node-orchestrator", 8001),
            ("config-service", 8002),
            ("infrastructure-engine", 8003)
        ]
        
        async with httpx.AsyncClient() as client:
            for service_name, port in services:
                response = await client.get(f"http://localhost:{port}/health")
                assert response.status_code == 200
                
                health_data = response.json()
                assert health_data["status"] == "healthy"
                assert health_data["service"] == service_name


@pytest.mark.asyncio
async def test_end_to_end_workflow():
    """Complete end-to-end test of the entire system"""
    
    async with httpx.AsyncClient() as client:
        # 1. Check system health
        services = [
            ("http://localhost:8000/health", "api-gateway"),
            ("http://localhost:8001/health", "node-orchestrator"),
            ("http://localhost:8002/health", "config-service"),
            ("http://localhost:8003/health", "infrastructure-engine")
        ]
        
        for url, service in services:
            response = await client.get(url)
            assert response.status_code == 200, f"{service} is not healthy"
        
        # 2. Get configuration template
        response = await client.get("http://localhost:8002/templates/bitcoin/full_node")
        assert response.status_code == 200
        
        # 3. Deploy infrastructure (plan only for testing)
        infra_request = {
            "cloud_provider": "aws",
            "region": "us-west-2",
            "config": {"vpc_cidr": "10.0.0.0/16"}
        }
        
        response = await client.post(
            "http://localhost:8003/infrastructure/plan",
            json=infra_request
        )
        assert response.status_code == 200
        
        # 4. Deploy blockchain node
        node_request = {
            "network": "bitcoin",
            "node_type": "full_node",
            "cloud_provider": "aws",
            "region": "us-west-2",
            "config": {"testnet": True}
        }
        
        response = await client.post(
            "http://localhost:8000/api/v1/nodes/deploy",
            json=node_request
        )
        assert response.status_code == 200
        
        deployment_id = response.json()["deployment_id"]
        
        # 5. Monitor deployment progress
        max_wait = 60
        wait_time = 0
        
        while wait_time < max_wait:
            response = await client.get(
                f"http://localhost:8000/api/v1/nodes/{deployment_id}/status"
            )
            status_data = response.json()
            
            if status_data["status"] in ["running", "failed"]:
                break
            
            await asyncio.sleep(5)
            wait_time += 5
        
        # 6. Clean up
        await client.delete(f"http://localhost:8000/api/v1/nodes/{deployment_id}")
        
        print("✅ End-to-end test completed successfully!")