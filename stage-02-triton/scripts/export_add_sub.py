#!/usr/bin/env python3
"""Export a minimal identity MatMul ONNX model compatible with Triton 24.07 (IR <= 10)."""

import argparse
import os
import numpy as np
import onnx
from onnx import TensorProto, helper


def export_model(out_path: str, dim: int = 16, opset: int = 14, ir_version: int = 10) -> None:
    resolved = os.path.expanduser(out_path)
    os.makedirs(os.path.dirname(resolved), exist_ok=True)

    weights = np.eye(dim, dtype=np.float32)
    init = helper.make_tensor("W", TensorProto.FLOAT, [dim, dim], weights.flatten().tolist())
    inp = helper.make_tensor_value_info("INPUT0", TensorProto.FLOAT, [None, dim])
    out = helper.make_tensor_value_info("OUTPUT0", TensorProto.FLOAT, [None, dim])
    node = helper.make_node("MatMul", ["INPUT0", "W"], ["OUTPUT0"])
    graph = helper.make_graph([node], "add_sub", [inp], [out], [init])

    model = helper.make_model(graph, opset_imports=[helper.make_opsetid("", opset)])
    model.ir_version = ir_version
    onnx.checker.check_model(model)
    onnx.save(model, resolved)
    print(f"OK: exported {resolved} (IR={model.ir_version}, opset={opset}, dims=[None,{dim}])")


def main() -> None:
    parser = argparse.ArgumentParser(description="Export add_sub ONNX model for Triton 24.07")
    parser.add_argument(
        "--out",
        default="~/triton-lab/model_repo/add_sub/1/model.onnx",
        help="Destination path for model.onnx",
    )
    args = parser.parse_args()
    export_model(args.out)


if __name__ == "__main__":
    main()
