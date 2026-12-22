# Avalanche L1 access-control test: report

**Provenance.** TESTED below means run and observed in an earlier sandbox session, whose log output was pasted into this session. This session did not rerun those tests. The raw logs from that session are in `results/`; the run counts, S3 receipt status and new validator weight were cross-checked against them. The source reading and the Q4 search were done in this session.

## Results

| Question | Result | Label | Evidence |
|---|---|---|---|
| Q1a Who may register a validator | Non-owner call reverted (`0x118cdaa7`, OwnableUnauthorizedAccount), mined with status 0x0. Owner call succeeded; registration completed after one P-chain retry; new validator active with weight 50 | TESTED, 2 runs | access-1, access-2 logs |
| Q1b Can a non-validator sync | Default config: yes. `validatorOnly: true`: a fresh unlisted node did not bootstrap (HTTP 503) within the observed window; after adding it to `allowedNodes` it synced. The already synced outsider stopped at block 0x12 but still served its old data | TESTED, 2 runs | access-1, access-2 logs |
| Q2 TxAllowList | A mined. B rejected at RPC submission by V1, V2 and O: `cannot issue transaction from non-allow listed address: <B>`. Admin adding B enabled it; removal blocked it again. A could not add B (status 0x0) | TESTED, 2 runs | access logs |
| Q2 Deployer allow list | RPC accepted A's deployment; it was mined with status 0x0 and left no code. `eth_call`: `tx.origin <A> is not authorized to deploy a contract`. Admin control succeeded; A succeeded after being added and failed after removal | TESTED, 2 runs | access logs |
| Q3 Who may read | Validator V2 and non-validator O returned sender, the plain-text payment note and balances for a transaction submitted to V1 | TESTED, 2 runs | access logs |
| Q4 Read-privacy tool | No read restriction found among the Subnet-EVM precompiles. `validatorOnly` limits which nodes may connect, not what a synced node may read | READ FROM CODE (keyword search, not an audit) | `precompile/contracts/`, `subnets/config.go` 22-29 |
| Q4 eERC | Token-level: encrypts balances and amounts; senders and receivers stay public. Not run | DOCUMENTATION ONLY | https://docs.avax.network/integrations/encrypted-erc |
| Q5 S1: one validator skips pool check only | Transaction accepted by its RPC, never mined; block builder skipped it | TESTED, 2 runs | enforcement logs |
| Q5 S2: one validator skips pool and execution checks | It built a block containing the transaction. Unmodified nodes logged BAD BLOCK; height did not advance with it | TESTED, 1 rejected block per run, 2 runs | enforcement logs |
| Q5 S3 control: all 3 validators skip both | Block accepted by the validators; unmodified non-validator rejected it and stayed one block behind | TESTED, 2 runs | enforcement logs |

## Source locations (READ FROM CODE, v1.15.4, commit bcbf7be7a1f63cae85954a6e8ede1c52b2a8dfbb, under graft/subnet-evm/)

- Tx pool: `core/txpool/validation.go` 281-285
- Execution: `core/state_transition.go` 254-258
- Block building: `miner/worker.go` 375
- Block verification: `core/blockchain.go` 1463, leading to `core/state_processor.go`
- Deployer list: `params/hooks_libevm.go` 47-59

## What I tested: Avalanche L1 access controls

I ran a local Avalanche L1 on one machine using AvalancheGo and Subnet-EVM v1.15.4, with TxAllowList, ContractDeployerAllowList and a Proof of Authority ValidatorManager. All keys were throwaway. The Subnet-EVM plugins were built from source with a lower file descriptor limit.

Validator registration: an account that did not own the manager was refused. The owner registered a fourth validator successfully.

Joining and syncing: by default, a node that was not a validator synced the L1. With validatorOnly enabled, a new unlisted node did not finish bootstrapping while I observed it. It synced after its node ID was added to allowedNodes.

Sending and deploying: an enabled account could send transactions, while other accounts were rejected at RPC submission. Admin changes took effect on chain. An account allowed to send but not deploy had its deployment mined as a failed transaction.

Reading: another validator and the outsider node both returned the sender, the payment note and account balances. validatorOnly controls which nodes can connect; it does not hide data from a node that has it.

Privacy tooling: I found no read restriction among the Subnet-EVM precompiles. Encrypted ERC is documented as a token-level option for amounts and balances. I did not run it.

Where the rule is enforced: when one validator skipped only the transaction pool check, block building still excluded the transaction. When it also skipped the execution check, it built a block that unmodified nodes rejected. When all three validators skipped both checks, they accepted such a block, while an unmodified observer rejected it. In this test, the transaction allow list was enforced during block verification, not only at pool admission.

## Versions

- AvalancheGo and Subnet-EVM v1.15.4, commit bcbf7be7a1f63cae85954a6e8ede1c52b2a8dfbb
- Release: https://github.com/ava-labs/avalanchego/releases/tag/v1.15.4
- icm-contracts validator-manager-v2.1.0, commit 4d5ab0b6
- Go 1.27.5 (go.mod specifies 1.26.10)

## Caveats

- All plugins, including the control, were built from source with the fd limit changed from the default to 20000. The release plugin binary was not run.
- Some Go dependencies came from GitHub mirrors, unreachable ones were empty stubs, and go-bip39 was replaced by the cosmos fork.
- The P-chain epoch was shortened to 4 s, two primary nodes were used, and registration needed a retry with filler P-chain transactions.
- The tests were split into two phases (access, enforcement), not one foreground call.
- In S2, the second transaction of each run produced no BAD BLOCK line, so it is not counted as a repeat. Cause not checked.
- S1 to S3 used TxAllowList only. Block-level enforcement of the deployer list was not tested.
- The enforcement phase used 3 validators. Behavior with other validator counts or stake weights was not tested.
- `validatorOnly` is node configuration, not an on-chain rule.
- Logs truncate long RPC output, and `node-*.txt` files are excerpts of node logs. Logs of earlier failed attempts were not kept.
- Genesis files in `results/` may not correspond exactly to every run (timestamps and keys are generated per run).
- One machine, one version, local simulation. No performance or production claims.

## How to reproduce

1. Place AvalancheGo v1.15.4 release and source under `/home/claude/work/` (`avalanchego-v1.15.4/`, `src/`).
2. Set up Go modules (`scripts/goenv.sh`, `mirror.py`, `auto.py`, `resolve.sh`).
3. Build the control plugin with `patches/patch-fdlimit.diff` applied, into `plugins-control/`. Build `plugins-skiptx/` and `plugins-skipboth/` with the matching skip patch on top (`scripts/build.sh`). The plugin file name is the VM ID `srEXiWaHuhNyGwPUi444Tu47ZEDwxTWrbQiuD7FmgSAQ6X7Dy`.
4. Copy `harness/*.go` to `src/l1harness/` and build (`scripts/bh.sh`). Copy `scripts/extract.sh` to the work directory.
5. Run `./run.sh`.

### Notes

- Paths in `deps/go.mod` (stub modules), the harness and the scripts are absolute: use `/home/claude/work` or edit them first.
- Get AvalancheGo v1.15.4 source (commit above) and release binary from GitHub. Put the source in `work/src`, then overwrite `go.mod` and `go.sum` with those in `deps/`.
- Copy `mirrors/` to `work/mirrors/` and `contracts.json` to `work/`. The `.git` folders inside mirrors are not included.
- `patch-fdlimit.diff` is applied to all three plugin builds; it is only needed where the fd limit is that low.
- `contracts.json` is enough to run the harness. Recompiling needs icm-contracts validator-manager-v2.1.0 with submodules and solc 0.8.25 (`solc/`).
