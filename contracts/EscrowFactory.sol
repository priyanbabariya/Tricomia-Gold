// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "./EscrowProxy.sol";

/**
 * @title EscrowFactory
 * @dev A factory contract for deploying EscrowProxy contracts with a shared logic contract.
 * This contract uses AccessControl for role-based access management and UUPS for upgradeability.
 */
contract EscrowFactory is
    Initializable,
    AccessControlUpgradeable,
    UUPSUpgradeable
{
    // Define a role for deploying proxies
    bytes32 public constant DEPLOYER_ROLE = keccak256("DEPLOYER_ROLE");
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");

    // Global variable for the logic contract address
    address public logic;

    // Array to store all deployed proxy addresses
    address[] public deployedEscrows;

    // Event emitted when a new proxy is deployed
    event ProxyDeployed(
        address indexed proxyAddress,
        address indexed logicAddress,
        string orderId
    );

    /**
     * @dev Initializer to initialize the logic contract address and roles.
     * Replaces the constructor for upgradeable contracts.
     * @param _logic The address of the logic contract.
     * @param _admin The address of the admin role.
     */
    function initialize(
        address _logic,
        address _admin,
        address _deployer,
        address _defaultAdmin
    ) public initializer {
        // Set the logic contract address
        logic = _logic;

        // Grant the deployer role to the contract deployer
        _grantRole(DEPLOYER_ROLE, _deployer);
        // Grant the admin role to the specified address
        _grantRole(ADMIN_ROLE, _admin);
        _grantRole(DEFAULT_ADMIN_ROLE, _defaultAdmin);

        // Initialize the UUPSUpgradeable contract
        __UUPSUpgradeable_init();
    }

    /**
     * @dev Deploys a new EscrowProxy contract.
     * @param _data The initialization data for the proxy.
     * @return The address of the deployed proxy.
     */
    function deployProxy(bytes memory _data, string calldata orderId)
        external
        onlyRole(DEPLOYER_ROLE)
        returns (address)
    {
        // Deploy a new EscrowProxy with the logic contract and initialization data
        EscrowProxy proxy = new EscrowProxy(logic, _data);
        address proxyAddress = address(proxy);

        // Add the deployed proxy address to the array
        deployedEscrows.push(proxyAddress);

        // Emit an event with the proxy and logic addresses
        emit ProxyDeployed(proxyAddress, logic, orderId);

        return proxyAddress;
    }

    /**
     * @dev Updates the logic contract address.
     * @param _newLogic The address of the new logic contract.
     */
    function setLogic(address _newLogic) external onlyRole(ADMIN_ROLE) {
        logic = _newLogic;
    }

    /**
     * @dev Returns a paginated list of deployed proxy addresses.
     * @param start The starting index from which to retrieve addresses.
     * @param count The number of addresses to retrieve from the starting index.
     * @return An array of deployed proxy addresses.
     */
    function getDeployedEscrowss(uint256 start, uint256 count)
        external
        view
        returns (address[] memory)
    {
        uint256 total = deployedEscrows.length;
        if (start >= total) {
            return new address[](0);
        }
        uint256 end = start + count;
        if (end > total) {
            end = total;
        }
        uint256 length = end - start;
        address[] memory escrows = new address[](length);
        for (uint256 i = 0; i < length; i++) {
            escrows[i] = deployedEscrows[start + i];
        }
        return escrows;
    }

    /**
     * @dev Internal function to authorize upgrades.
     * Can only be called by the admin.
     */
    function _authorizeUpgrade(address newImplementation)
        internal
        override
        onlyRole(ADMIN_ROLE)
    {}
}
