// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";

interface IUnykornDNA {
    function GENOME_HASH() external view returns (bytes32);
}

contract UnykornGenesisFlag is ERC721URIStorage {
    address public immutable DNA_CONTRACT;
    address public immutable deployer;
    uint256 public immutable timestamp;

    string public constant DNA_URI =
        "ipfs://unykorn.genesis.flag.metadata.json";

    event GenesisFlagMinted(address indexed to, bytes32 genomeHash, uint256 timestamp);

    constructor(address _dna) ERC721("Unykorn Genesis Flag", "UNY-GEN0") {
        DNA_CONTRACT = _dna;
        deployer = msg.sender;
        timestamp = block.timestamp;

        _safeMint(msg.sender, 0);
        _setTokenURI(0, DNA_URI);

        bytes32 genomeHash = IUnykornDNA(_dna).GENOME_HASH();
        emit GenesisFlagMinted(msg.sender, genomeHash, timestamp);
    }
}
