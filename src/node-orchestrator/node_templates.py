"""
Kubernetes pod templates for different blockchain nodes
"""

from typing import Dict, Any
from kubernetes import client


def get_node_template(network: str, node_type: str, config: Dict[str, Any]) -> client.V1PodSpec:
    """Get Kubernetes pod template for blockchain node"""
    
    if network == "bitcoin":
        return get_bitcoin_template(node_type, config)
    elif network == "ethereum":
        return get_ethereum_template(node_type, config)
    elif network == "solana":
        return get_solana_template(node_type, config)
    else:
        raise ValueError(f"Unsupported network: {network}")


def get_bitcoin_template(node_type: str, config: Dict[str, Any]) -> client.V1PodSpec:
    """Bitcoin node template"""
    
    # Default Bitcoin configuration
    bitcoin_args = [
        "bitcoind",
        "-server",
        "-rpcallowip=0.0.0.0/0",
        "-rpcbind=0.0.0.0",
        "-txindex=1"
    ]
    
    # Add testnet for development
    if config.get("testnet", True):
        bitcoin_args.append("-testnet=1")
    
    # Add custom RPC credentials
    if config.get("rpc_user"):
        bitcoin_args.append(f"-rpcuser={config['rpc_user']}")
    if config.get("rpc_password"):
        bitcoin_args.append(f"-rpcpassword={config['rpc_password']}")
    
    container = client.V1Container(
        name="bitcoin-node",
        image="bitcoin/bitcoin:25.0",
        command=bitcoin_args,
        ports=[
            client.V1ContainerPort(container_port=8333, name="p2p"),
            client.V1ContainerPort(container_port=8332, name="rpc")
        ],
        resources=client.V1ResourceRequirements(
            requests={
                "cpu": config.get("cpu_request", "500m"),
                "memory": config.get("memory_request", "2Gi")
            },
            limits={
                "cpu": config.get("cpu_limit", "2"),
                "memory": config.get("memory_limit", "4Gi")
            }
        ),
        volume_mounts=[
            client.V1VolumeMount(
                name="bitcoin-data",
                mount_path="/bitcoin/.bitcoin"
            )
        ],
        env=[
            client.V1EnvVar(name="BITCOIN_NETWORK", value="testnet" if config.get("testnet") else "mainnet")
        ]
    )
    
    return client.V1PodSpec(
        containers=[container],
        volumes=[
            client.V1Volume(
                name="bitcoin-data",
                persistent_volume_claim=client.V1PersistentVolumeClaimVolumeSource(
                    claim_name="bitcoin-data-pvc"
                )
            )
        ]
    )


def get_ethereum_template(node_type: str, config: Dict[str, Any]) -> client.V1PodSpec:
    """Ethereum node template"""
    
    # Default Geth configuration
    geth_args = [
        "geth",
        "--http",
        "--http.addr=0.0.0.0",
        "--http.port=8545",
        "--http.corsdomain=*",
        "--ws",
        "--ws.addr=0.0.0.0",
        "--ws.port=8546",
        "--ws.origins=*"
    ]
    
    # Add network selection
    if config.get("network", "sepolia") == "sepolia":
        geth_args.append("--sepolia")
    elif config.get("network") == "goerli":
        geth_args.append("--goerli")
    
    # Add sync mode
    sync_mode = config.get("sync_mode", "snap")
    geth_args.append(f"--syncmode={sync_mode}")
    
    container = client.V1Container(
        name="ethereum-node",
        image="ethereum/client-go:v1.13.0",
        command=geth_args,
        ports=[
            client.V1ContainerPort(container_port=30303, name="p2p"),
            client.V1ContainerPort(container_port=8545, name="http-rpc"),
            client.V1ContainerPort(container_port=8546, name="ws-rpc")
        ],
        resources=client.V1ResourceRequirements(
            requests={
                "cpu": config.get("cpu_request", "1"),
                "memory": config.get("memory_request", "4Gi")
            },
            limits={
                "cpu": config.get("cpu_limit", "4"),
                "memory": config.get("memory_limit", "8Gi")
            }
        ),
        volume_mounts=[
            client.V1VolumeMount(
                name="ethereum-data",
                mount_path="/root/.ethereum"
            )
        ],
        env=[
            client.V1EnvVar(name="ETHEREUM_NETWORK", value=config.get("network", "sepolia"))
        ]
    )
    
    return client.V1PodSpec(
        containers=[container],
        volumes=[
            client.V1Volume(
                name="ethereum-data",
                persistent_volume_claim=client.V1PersistentVolumeClaimVolumeSource(
                    claim_name="ethereum-data-pvc"
                )
            )
        ]
    )


def get_solana_template(node_type: str, config: Dict[str, Any]) -> client.V1PodSpec:
    """Solana node template"""
    
    if node_type == "validator":
        return get_solana_validator_template(config)
    else:
        return get_solana_rpc_template(config)


def get_solana_validator_template(config: Dict[str, Any]) -> client.V1PodSpec:
    """Solana validator template"""
    
    solana_args = [
        "solana-validator",
        "--ledger", "/solana/ledger",
        "--accounts", "/solana/accounts",
        "--log", "/solana/logs/validator.log",
        "--rpc-port", "8899",
        "--entrypoint", "entrypoint.testnet.solana.com:8001",
        "--expected-genesis-hash", "4uhcVJyU9pJkvQyS88uRDiswHXSCkY3zQawwpjk2NsNY",
        "--identity", "/solana/validator-keypair.json",
        "--vote-account", "/solana/vote-account-keypair.json",
        "--known-validator", "5D1fNXzvv5NjV1ysLjirC4WY92RNsVH18vjmcszZd8on",
        "--only-known-rpc",
        "--no-untrusted-rpc"
    ]
    
    # Add testnet for development
    if not config.get("mainnet", False):
        solana_args.extend([
            "--entrypoint", "entrypoint.testnet.solana.com:8001",
            "--expected-genesis-hash", "4uhcVJyU9pJkvQyS88uRDiswHXSCkY3zQawwpjk2NsNY"
        ])
    
    container = client.V1Container(
        name="solana-validator",
        image="solanalabs/solana:v1.16.0",
        command=solana_args,
        ports=[
            client.V1ContainerPort(container_port=8899, name="rpc"),
            client.V1ContainerPort(container_port=8900, name="rpc-pubsub"),
            client.V1ContainerPort(container_port=8001, name="gossip")
        ],
        resources=client.V1ResourceRequirements(
            requests={
                "cpu": config.get("cpu_request", "2"),
                "memory": config.get("memory_request", "8Gi")
            },
            limits={
                "cpu": config.get("cpu_limit", "8"),
                "memory": config.get("memory_limit", "16Gi")
            }
        ),
        volume_mounts=[
            client.V1VolumeMount(
                name="solana-data",
                mount_path="/solana"
            )
        ],
        env=[
            client.V1EnvVar(name="SOLANA_NETWORK", value="testnet" if not config.get("mainnet") else "mainnet")
        ]
    )
    
    return client.V1PodSpec(
        containers=[container],
        volumes=[
            client.V1Volume(
                name="solana-data",
                persistent_volume_claim=client.V1PersistentVolumeClaimVolumeSource(
                    claim_name="solana-data-pvc"
                )
            )
        ]
    )


def get_solana_rpc_template(config: Dict[str, Any]) -> client.V1PodSpec:
    """Solana RPC node template"""
    
    solana_args = [
        "solana-validator",
        "--ledger", "/solana/ledger",
        "--accounts", "/solana/accounts",
        "--log", "/solana/logs/validator.log",
        "--rpc-port", "8899",
        "--entrypoint", "entrypoint.testnet.solana.com:8001",
        "--expected-genesis-hash", "4uhcVJyU9pJkvQyS88uRDiswHXSCkY3zQawwpjk2NsNY",
        "--no-voting",
        "--enable-rpc-transaction-history",
        "--enable-extended-tx-metadata-storage"
    ]
    
    container = client.V1Container(
        name="solana-rpc",
        image="solanalabs/solana:v1.16.0",
        command=solana_args,
        ports=[
            client.V1ContainerPort(container_port=8899, name="rpc"),
            client.V1ContainerPort(container_port=8900, name="rpc-pubsub")
        ],
        resources=client.V1ResourceRequirements(
            requests={
                "cpu": config.get("cpu_request", "1"),
                "memory": config.get("memory_request", "4Gi")
            },
            limits={
                "cpu": config.get("cpu_limit", "4"),
                "memory": config.get("memory_limit", "8Gi")
            }
        ),
        volume_mounts=[
            client.V1VolumeMount(
                name="solana-data",
                mount_path="/solana"
            )
        ]
    )
    
    return client.V1PodSpec(
        containers=[container],
        volumes=[
            client.V1Volume(
                name="solana-data",
                persistent_volume_claim=client.V1PersistentVolumeClaimVolumeSource(
                    claim_name="solana-data-pvc"
                )
            )
        ]
    )