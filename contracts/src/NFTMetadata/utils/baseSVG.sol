//SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {svg} from "./SVG.sol";
import {utils, LibString, numUtils} from "./Utils.sol";
import "./FixedAssets.sol";

library baseSVG {
    string constant GEIST = 'style="font-family: Geist, sans-serif" ';
    string constant FLORIN_GREEN = "#0f3d2e";
    string constant INK = "#eeeeee";
    string constant SOFT = "#a9c9b6";

    function _svgProps() internal pure returns (string memory) {
        return string.concat(
            svg.prop("width", "300"),
            svg.prop("height", "244"),
            svg.prop("viewBox", "0 0 300 244"),
            svg.prop("style", "background:none")
        );
    }

    function _baseElements(FixedAssetReader _assetReader) internal view returns (string memory) {
        return string.concat(
            svg.rect(
                string.concat(
                    svg.prop("fill", FLORIN_GREEN),
                    svg.prop("rx", "8"),
                    svg.prop("width", "300"),
                    svg.prop("height", "244")
                )
            ),
            _styles(_assetReader),
            _florinLogo(),
            _divider("56"),
            _divider("196"),
            _staticTextEls()
        );
    }

    function _styles(FixedAssetReader _assetReader) private view returns (string memory) {
        return svg.el(
            "style",
            utils.NULL,
            string.concat(
                '@font-face { font-family: "Geist"; src: url("data:font/woff2;utf-8;base64,',
                _assetReader.readAsset(bytes4(keccak256("geist"))),
                '"); }'
            )
        );
    }

    function _florinLogo() internal pure returns (string memory) {
        return svg.el(
            "svg",
            string.concat(
                svg.prop("x", "16"),
                svg.prop("y", "20"),
                svg.prop("width", "18"),
                svg.prop("height", "21"),
                svg.prop("viewBox", "0 0 687 793"),
                svg.prop("fill", INK)
            ),
            string.concat(
                svg.path(
                    "M0 339H88A150 150 0 0 1 238 489V578H0ZM687 339V578H449V489A150 150 0 0 1 599 339ZM224 554H463V793H224Z"
                ),
                svg.rect(
                    string.concat(
                        svg.prop("x", "224"),
                        svg.prop("y", "21"),
                        svg.prop("width", "239"),
                        svg.prop("height", "239"),
                        svg.prop("rx", "68"),
                        svg.prop("transform", "rotate(45 343.5 140.5)")
                    )
                )
            )
        );
    }

    function _divider(string memory _y) internal pure returns (string memory) {
        return svg.line(
            string.concat(
                svg.prop("x1", "16"),
                svg.prop("x2", "284"),
                svg.prop("y1", _y),
                svg.prop("y2", _y),
                svg.prop("stroke", SOFT),
                svg.prop("stroke-opacity", "0.3")
            )
        );
    }

    function _labelEl(string memory _label, string memory _y) internal pure returns (string memory) {
        return svg.text(
            string.concat(
                GEIST, svg.prop("x", "16"), svg.prop("y", _y), svg.prop("font-size", "14"), svg.prop("fill", SOFT)
            ),
            _label
        );
    }

    function _unitEl(string memory _unit, string memory _y) internal pure returns (string memory) {
        return svg.text(
            string.concat(
                GEIST,
                svg.prop("text-anchor", "end"),
                svg.prop("x", "284"),
                svg.prop("y", _y),
                svg.prop("font-size", "11"),
                svg.prop("letter-spacing", "0.44"),
                svg.prop("fill", SOFT)
            ),
            _unit
        );
    }

    function _staticTextEls() internal pure returns (string memory) {
        return string.concat(
            _labelEl("Collateral", "100"),
            _labelEl("Debt", "138"),
            _labelEl("Interest Rate", "176"),
            _unitEl("%", "176"),
            _labelEl("Owner", "222")
        );
    }

    function _formattedDynamicEl(string memory _value, uint256 _x, uint256 _y) internal pure returns (string memory) {
        return svg.text(
            string.concat(
                GEIST,
                svg.prop("text-anchor", "end"),
                svg.prop("x", LibString.toString(_x)),
                svg.prop("y", LibString.toString(_y)),
                svg.prop("font-size", "20"),
                svg.prop("fill", INK)
            ),
            _value
        );
    }

    function _formattedIdEl(string memory _id) internal pure returns (string memory) {
        return svg.text(
            string.concat(
                GEIST,
                svg.prop("text-anchor", "end"),
                svg.prop("x", "284"),
                svg.prop("y", "36"),
                svg.prop("font-size", "14"),
                svg.prop("fill", INK)
            ),
            _id
        );
    }

    function _formattedAddressEl(address _address) internal pure returns (string memory) {
        return svg.text(
            string.concat(
                GEIST,
                svg.prop("text-anchor", "end"),
                svg.prop("x", "284"),
                svg.prop("y", "222"),
                svg.prop("font-size", "14"),
                svg.prop("fill", INK)
            ),
            string.concat(
                LibString.slice(LibString.toHexStringChecksummed(_address), 0, 6),
                "...",
                LibString.slice(LibString.toHexStringChecksummed(_address), 38, 42)
            )
        );
    }

    // Token symbols as text units, so collateral without a stored logo still renders.
    function _unitEls(string memory _collSymbol, string memory _debtSymbol) internal pure returns (string memory) {
        return string.concat(_unitEl(_collSymbol, "100"), _unitEl(_debtSymbol, "138"));
    }

    function _statusEl(string memory _status) internal pure returns (string memory) {
        return svg.text(
            string.concat(
                GEIST, svg.prop("x", "42"), svg.prop("y", "36"), svg.prop("font-size", "14"), svg.prop("fill", INK)
            ),
            _status
        );
    }

    function _dynamicTextEls(uint256 _debt, uint256 _coll, uint256 _annualInterestRate)
        internal
        pure
        returns (string memory)
    {
        return string.concat(
            _formattedDynamicEl(numUtils.toLocaleString(_coll, 18, 4), 238, 100),
            _formattedDynamicEl(numUtils.toLocaleString(_debt, 18, 2), 238, 138),
            _formattedDynamicEl(numUtils.toLocaleString(_annualInterestRate, 16, 2), 238, 176)
        );
    }
}
