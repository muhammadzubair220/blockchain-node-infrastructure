// K6 Performance Test Suite for Blockchain Infrastructure API
// Professional load testing with comprehensive scenarios

import http from 'k6/http';
import { check, sleep } from 'k6';
import { Rate, Trend, Counter } from 'k6/metrics';

// Custom metrics
const errorRate = new Rate('errors');
const deploymentTime = new Trend('deployment_time');
const apiResponseTime = new Trend('api_response_time');
const deploymentCounter = new Counter('deployments_created');

// Test configuration
export const options = {
  stages: [
    { duration: '2m', target: 10 },   // Ramp up to 10 users
    { duration: '5m', target: 10 },   // Stay at 10 users
    { duration: '2m', target: 20 },   // Ramp up to 20 users
    { duration: '5m', target: 20 },   // Stay at 20 users
    { duration: '2m', target: 0 },    // Ramp down to 0 users
  ],
  thresholds: {
    http_req_duration: ['p(95)<2000'], // 95% of requests must complete below 2s
    http_req_failed: ['rate<0.1'],     // Error rate must be below 10%
    errors: ['rate<0.1'],              // Custom error rate below 10%
    deployment_time: ['p(95)<30000'],  // 95% of deployments under 30s
  },
};

// Base URL configuration
const BASE_URL = __ENV.BASE_URL || 'http://localhost:8000';

// Test data
const deploymentRequests = [
  {
    network: 'bitcoin',
    node_type: 'full_node',
    cloud_provider: 'aws',
    region: 'us-west-2',
    config: { testnet: true, cpu_request: '500m', memory_request: '2Gi' }
  },
  {
    network: 'ethereum',
    node_type: 'full_node',
    cloud_provider: 'aws',
    region: 'us-west-2',
    config: { network: 'sepolia', sync_mode: 'snap' }
  },
  {
    network: 'solana',
    node_type: 'rpc_node',
    cloud_provider: 'aws',
    region: 'us-west-2',
    config: { mainnet: false }
  }
];

// Authentication token (if required)
const authToken = __ENV.AUTH_TOKEN || '';

// HTTP headers
const headers = {
  'Content-Type': 'application/json',
  ...(authToken && { 'Authorization': `Bearer ${authToken}` })
};

export default function () {
  // Test scenario selection based on iteration
  const scenario = Math.floor(Math.random() * 4);
  
  switch (scenario) {
    case 0:
      testHealthEndpoints();
      break;
    case 1:
      testNodeDeployment();
      break;
    case 2:
      testNodeStatusQueries();
      break;
    case 3:
      testConfigurationService();
      break;
  }
  
  sleep(1);
}

function testHealthEndpoints() {
  const services = [
    { name: 'api-gateway', port: 8000 },
    { name: 'node-orchestrator', port: 8001 },
    { name: 'config-service', port: 8002 },
    { name: 'infrastructure-engine', port: 8003 }
  ];
  
  services.forEach(service => {
    const response = http.get(`http://localhost:${service.port}/health`);
    
    const success = check(response, {
      [`${service.name} health check status is 200`]: (r) => r.status === 200,
      [`${service.name} health check response time < 500ms`]: (r) => r.timings.duration < 500,
      [`${service.name} returns healthy status`]: (r) => {
        try {
          const body = JSON.parse(r.body);
          return body.status === 'healthy';
        } catch (e) {
          return false;
        }
      }
    });
    
    errorRate.add(!success);
    apiResponseTime.add(response.timings.duration);
  });
}

function testNodeDeployment() {
  const deploymentRequest = deploymentRequests[Math.floor(Math.random() * deploymentRequests.length)];
  
  // Step 1: Submit deployment request
  const deployResponse = http.post(
    `${BASE_URL}/api/v1/nodes/deploy`,
    JSON.stringify(deploymentRequest),
    { headers }
  );
  
  const deploySuccess = check(deployResponse, {
    'deployment request status is 200': (r) => r.status === 200,
    'deployment request response time < 2s': (r) => r.timings.duration < 2000,
    'deployment returns deployment_id': (r) => {
      try {
        const body = JSON.parse(r.body);
        return body.deployment_id && body.status === 'initiated';
      } catch (e) {
        return false;
      }
    }
  });
  
  if (!deploySuccess) {
    errorRate.add(1);
    return;
  }
  
  const deploymentId = JSON.parse(deployResponse.body).deployment_id;
  deploymentCounter.add(1);
  
  // Step 2: Monitor deployment status
  const startTime = Date.now();
  let deploymentComplete = false;
  let attempts = 0;
  const maxAttempts = 10; // Limit attempts to prevent infinite loops
  
  while (!deploymentComplete && attempts < maxAttempts) {
    sleep(2); // Wait 2 seconds between status checks
    attempts++;
    
    const statusResponse = http.get(`${BASE_URL}/api/v1/nodes/${deploymentId}/status`);
    
    const statusSuccess = check(statusResponse, {
      'status check returns 200': (r) => r.status === 200,
      'status check response time < 1s': (r) => r.timings.duration < 1000
    });
    
    if (statusSuccess) {
      try {
        const statusBody = JSON.parse(statusResponse.body);
        if (statusBody.status === 'running' || statusBody.status === 'failed') {
          deploymentComplete = true;
          const deploymentDuration = Date.now() - startTime;
          deploymentTime.add(deploymentDuration);
          
          // Clean up: delete the deployment
          const deleteResponse = http.del(`${BASE_URL}/api/v1/nodes/${deploymentId}`);
          check(deleteResponse, {
            'deployment deletion status is 200': (r) => r.status === 200
          });
        }
      } catch (e) {
        errorRate.add(1);
        break;
      }
    } else {
      errorRate.add(1);
      break;
    }
  }
  
  if (!deploymentComplete) {
    errorRate.add(1);
  }
}

function testNodeStatusQueries() {
  // Test listing all deployments
  const listResponse = http.get(`${BASE_URL}/api/v1/nodes`, { headers });
  
  const listSuccess = check(listResponse, {
    'list deployments status is 200': (r) => r.status === 200,
    'list deployments response time < 1s': (r) => r.timings.duration < 1000,
    'list deployments returns array': (r) => {
      try {
        const body = JSON.parse(r.body);
        return Array.isArray(body);
      } catch (e) {
        return false;
      }
    }
  });
  
  errorRate.add(!listSuccess);
  apiResponseTime.add(listResponse.timings.duration);
  
  // If there are existing deployments, test status queries
  if (listSuccess) {
    try {
      const deployments = JSON.parse(listResponse.body);
      if (deployments.length > 0) {
        const randomDeployment = deployments[Math.floor(Math.random() * deployments.length)];
        
        const statusResponse = http.get(
          `${BASE_URL}/api/v1/nodes/${randomDeployment.deployment_id}/status`,
          { headers }
        );
        
        const statusSuccess = check(statusResponse, {
          'individual status check returns 200': (r) => r.status === 200,
          'individual status response time < 500ms': (r) => r.timings.duration < 500
        });
        
        errorRate.add(!statusSuccess);
        apiResponseTime.add(statusResponse.timings.duration);
      }
    } catch (e) {
      errorRate.add(1);
    }
  }
}

function testConfigurationService() {
  const configServiceUrl = 'http://localhost:8002';
  
  // Test template listing
  const templatesResponse = http.get(`${configServiceUrl}/templates`);
  
  const templatesSuccess = check(templatesResponse, {
    'templates list status is 200': (r) => r.status === 200,
    'templates list response time < 1s': (r) => r.timings.duration < 1000,
    'templates list returns array': (r) => {
      try {
        const body = JSON.parse(r.body);
        return Array.isArray(body);
      } catch (e) {
        return false;
      }
    }
  });
  
  errorRate.add(!templatesSuccess);
  apiResponseTime.add(templatesResponse.timings.duration);
  
  // Test specific template retrieval
  const networks = ['bitcoin', 'ethereum', 'solana'];
  const nodeTypes = ['full_node', 'validator', 'rpc_node'];
  
  const network = networks[Math.floor(Math.random() * networks.length)];
  const nodeType = nodeTypes[Math.floor(Math.random() * nodeTypes.length)];
  
  const templateResponse = http.get(`${configServiceUrl}/templates/${network}/${nodeType}`);
  
  const templateSuccess = check(templateResponse, {
    'template retrieval status is 200 or 404': (r) => r.status === 200 || r.status === 404,
    'template retrieval response time < 500ms': (r) => r.timings.duration < 500
  });
  
  errorRate.add(!templateSuccess);
  apiResponseTime.add(templateResponse.timings.duration);
  
  // Test configuration rendering
  if (templateResponse.status === 200) {
    const renderRequest = {
      network: network,
      node_type: nodeType,
      parameters: {
        testnet: true,
        cpu_request: '500m',
        memory_request: '2Gi'
      }
    };
    
    const renderResponse = http.post(
      `${configServiceUrl}/render`,
      JSON.stringify(renderRequest),
      { headers }
    );
    
    const renderSuccess = check(renderResponse, {
      'config render status is 200': (r) => r.status === 200,
      'config render response time < 1s': (r) => r.timings.duration < 1000
    });
    
    errorRate.add(!renderSuccess);
    apiResponseTime.add(renderResponse.timings.duration);
  }
}

// Setup function (runs once per VU)
export function setup() {
  console.log('Starting performance tests...');
  
  // Verify all services are healthy before starting tests
  const services = [
    { name: 'api-gateway', port: 8000 },
    { name: 'node-orchestrator', port: 8001 },
    { name: 'config-service', port: 8002 },
    { name: 'infrastructure-engine', port: 8003 }
  ];
  
  let allHealthy = true;
  
  services.forEach(service => {
    const response = http.get(`http://localhost:${service.port}/health`);
    if (response.status !== 200) {
      console.error(`Service ${service.name} is not healthy (status: ${response.status})`);
      allHealthy = false;
    }
  });
  
  if (!allHealthy) {
    throw new Error('Not all services are healthy. Aborting performance tests.');
  }
  
  console.log('All services are healthy. Starting load tests...');
  return { servicesHealthy: true };
}

// Teardown function (runs once after all VUs finish)
export function teardown(data) {
  console.log('Performance tests completed.');
  console.log(`Total deployments created: ${deploymentCounter.value}`);
}