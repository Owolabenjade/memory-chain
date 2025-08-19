import { describe, expect, it, beforeEach } from "vitest";
import { Cl } from "@stacks/transactions";
import * as fs from 'fs'; // Import Node's fs module

const accounts = simnet.getAccounts();
const deployer = accounts.get("deployer")!;
const wallet1 = accounts.get("wallet_1")!;

describe("Memory Vault Contract", () => {
  beforeEach(() => {
    // Read the contract file using Node.js fs module
    const contractCode = fs.readFileSync("./contracts/memory-vault.clar", "utf-8");
    
    // Deploy the contract to the simnet
    simnet.deployContract("memory-vault", contractCode, null, deployer);
  });

  it("should create a memory successfully", () => {
    const { result } = simnet.callPublicFn(
      "memory-vault",
      "create-memory",
      [
        Cl.stringAscii("My First Memory"),
        Cl.stringAscii("QmX7eQGvKjJpG8rVkzLz4YgB5rD9nQ2wE3cF8tH6mS4pL7"),
        Cl.stringAscii("private"),
        Cl.stringAscii("story"),
        Cl.stringAscii("A special family story")
      ],
      deployer
    );

    expect(result).toBeOk(Cl.uint(1));
  });

  it("should reject invalid memory type", () => {
    const { result } = simnet.callPublicFn(
      "memory-vault",
      "create-memory",
      [
        Cl.stringAscii("Invalid Memory"),
        Cl.stringAscii("QmX7eQGvKjJpG8rVkzLz4YgB5rD9nQ2wE3cF8tH6mS4pL7"),
        Cl.stringAscii("private"),
        Cl.stringAscii("invalid-type"),
        Cl.stringAscii("Test metadata")
      ],
      deployer
    );

    expect(result).toBeErr(Cl.uint(400));
  });

  it("should reject empty title", () => {
    const { result } = simnet.callPublicFn(
      "memory-vault",
      "create-memory",
      [
        Cl.stringAscii(""),
        Cl.stringAscii("QmX7eQGvKjJpG8rVkzLz4YgB5rD9nQ2wE3cF8tH6mS4pL7"),
        Cl.stringAscii("private"),
        Cl.stringAscii("story"),
        Cl.stringAscii("Test metadata")
      ],
      deployer
    );

    expect(result).toBeErr(Cl.uint(403));
  });

  it("should track memory count correctly", () => {
    // Check initial count
    const { result: initialCount } = simnet.callReadOnlyFn(
      "memory-vault",
      "get-memory-count",
      [],
      deployer
    );
    expect(initialCount).toBeUint(0);

    // Create a memory
    simnet.callPublicFn(
      "memory-vault",
      "create-memory",
      [
        Cl.stringAscii("Test Memory"),
        Cl.stringAscii("QmX7eQGvKjJpG8rVkzLz4YgB5rD9nQ2wE3cF8tH6mS4pL7"),
        Cl.stringAscii("private"),
        Cl.stringAscii("story"),
        Cl.stringAscii("Test metadata")
      ],
      deployer
    );

    // Check updated count
    const { result: newCount } = simnet.callReadOnlyFn(
      "memory-vault",
      "get-memory-count",
      [],
      deployer
    );
    expect(newCount).toBeUint(1);
  });

  it("should allow granting access to other users", () => {
    // Create a memory first
    const createResult = simnet.callPublicFn(
      "memory-vault",
      "create-memory",
      [
        Cl.stringAscii("Shared Memory"),
        Cl.stringAscii("QmX7eQGvKjJpG8rVkzLz4YgB5rD9nQ2wE3cF8tH6mS4pL7"),
        Cl.stringAscii("family"),
        Cl.stringAscii("story"),
        Cl.stringAscii("A story to share")
      ],
      deployer
    );

    expect(createResult.result).toBeOk(Cl.uint(1));

    // Grant access to wallet1
    const grantResult = simnet.callPublicFn(
      "memory-vault",
      "grant-access",
      [
        Cl.uint(1),
        Cl.principal(wallet1),
        Cl.bool(true),
        Cl.bool(false)
      ],
      deployer
    );

    expect(grantResult.result).toBeOk(Cl.bool(true));

    // Check that wallet1 now has read access
    const accessResult = simnet.callReadOnlyFn(
      "memory-vault",
      "can-access-memory",
      [Cl.uint(1), Cl.principal(wallet1)],
      wallet1
    );

    const access = accessResult.result.expectTuple();
    expect(access["can-read"]).toBeBool(true);
    expect(access["can-edit"]).toBeBool(false);
  });
});