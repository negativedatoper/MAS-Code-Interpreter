// Checks the mesh half of the model round trip without a Roblox client.
//
// The encoder writes `entry.mesh` (meshType / meshId / textureId / scale /
// offset / vertexColor) and three consumers resolve it back through
// modelResolveMeshType:
//   - modelBuildLocalPart    (Instance.new("SpecialMesh") path)
//   - the chunk senders      (MeshType in meshSyncs, JSON and RBXM import)
//   - rbxmBuildPartInstance  (SpecialMesh written into a .rbxm)
// This file asserts the three agree, and that a file saved before meshType
// existed (no field at all) still resolves without an invisible FileMesh.
const fs = require('fs');
const path = require('path');

const file = path.join(__dirname, '..', 'mas-code-interpreter-latest.lua');
// The canonical file is LF; every pattern below assumes plain newlines.
const src = fs.readFileSync(file, 'utf8').split(/\r?\n/).join('\n');

let failures = 0;
function check(name, ok, detail) {
    console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${detail ? '  -> ' + detail : ''}`);
    if (!ok) failures++;
}

// 1. Every consumer must go through the shared resolver, not a hardcoded FileMesh.
const consumers = [
    ['modelBuildLocalPart', src.match(/if type\(entry\.mesh\) == "table" then\s*\n\s*local mesh = Instance\.new\("SpecialMesh"\)[\s\S]{0,900}?\n    end\n/)?.[0]],
    ['chunkSyncs', src.match(/if entry\.mesh then\s*\n\s*local meshType = modelResolveMeshType\(entry\)[\s\S]{0,700}?\n\s*\}\n/)?.[0]],
    ['rbxmWriter', src.match(/local mesh = rbxmNewInstance\("SpecialMesh", "Mesh"\)[\s\S]{0,900}?\n    end\n/)?.[0]],
];

for (const [name, block] of consumers) {
    check(`${name} found`, Boolean(block));
    if (!block) continue;
    check(`${name} uses modelResolveMeshType`, block.includes('modelResolveMeshType(entry)'), null);
    const hardcoded = /MeshType\s*=\s*Enum\.MeshType\.FileMesh/.test(block);
    check(`${name} no hardcoded FileMesh`, !hardcoded, null);
}

// 2. The encoder must actually write meshType on every mesh-producing branch:
//    MeshPart parts, SpecialMesh children, and SurfaceMesh children read from a
//    .rbxm (which is what a MeshType-only instance turns into).
const encoder = src.slice(src.indexOf('local function modelEncodePart'), src.indexOf('local function exportWorkspaceModel('));
const encoderMeshBlocks = encoder.match(/entry\.mesh = \{[\s\S]{0,700}?\n\s*\}\n/g) || [];
// Two branches: MeshPart parts and SpecialMesh children. SurfaceMesh children
// only exist inside a .rbxm, so they are built in rbxmEntryFromInstance below.
check('encoder has 2 mesh branches', encoderMeshBlocks.length === 2, `${encoderMeshBlocks.length} found`);
check('every encoder mesh branch records meshType',
    encoderMeshBlocks.length > 0 && encoderMeshBlocks.every(b => b.includes('meshType')), null);

const specialMeshBranch = encoderMeshBlocks.find(b => b.includes('meshType = meshType'));
check('SpecialMesh branch records MeshType', Boolean(specialMeshBranch));

const meshPartBranch = encoderMeshBlocks.find(b => b.includes('part.MeshId'));
check('MeshPart branch present', Boolean(meshPartBranch));

// 3. rbxmEntryFromInstance: a SurfaceMesh child (MeshType only, no MeshId) and a
//    scaled SpecialMesh child on a MeshPart must both land in entry.mesh.
const rbxmEnc = src.slice(src.indexOf('local function rbxmEntryFromInstance'), src.indexOf('local function rbxmIsPartClass'));
check('rbxm reads SurfaceMesh', rbxmEnc.includes('childClass == "SurfaceMesh"'));
check('rbxm reads MeshPart SpecialMesh Scale', /childClass == "SpecialMesh" and className == "MeshPart"/.test(rbxmEnc));
check('rbxm SpecialMesh child records MeshType', /rbxmEnumName\(Enum\.MeshType, rbxmProp\(child, "MeshType"\)/.test(rbxmEnc));
check('rbxm SurfaceMesh fallback is a real enum item', rbxmEnc.includes('rbxmEnumName(Enum.MeshType, rbxmProp(child, "MeshType"), "Brick")'), null);

// 4. The resolver: guarded Enum.MeshType lookup, numeric tokens, the old
//    Regular/Box alias, and the name-based recovery for entries saved with no
//    MeshType and an empty MeshId (an R6 head would otherwise be invisible).
const helper = src.match(/local function modelResolveMeshType\(entry\)[\s\S]{0,1800}?\nend\n/)?.[0];
check('modelResolveMeshType helper present', Boolean(helper));
if (helper) {
    check('guarded MeshType lookup in helper', helper.includes('local ok, value = pcall(function() return Enum.MeshType[text] end)'), null);
    check('numeric MeshType tokens handled', helper.includes('Enum.MeshType:GetEnumItems()'), null);
    check('Regular and Box map to Brick', helper.includes('text == "Regular" or text == "Box"') && helper.includes('text = "Brick"'), null);
    check('Head fallback by part name', helper.includes('Enum.MeshType.Head') && helper.includes('name:find("head"'), null);
    check('Torso fallback by part name', helper.includes('Enum.MeshType.Torso') && helper.includes('name:find("torso"'), null);
    check('non-empty MeshId stays FileMesh', helper.includes('Enum.MeshType.FileMesh'), null);
}
const resolverSites = (src.match(/modelResolveMeshType\(entry\)/g) || []).length;
check('resolver used by the three decode paths', resolverSites >= 3, `${resolverSites} sites`);

// 5. JSON decode accepts capitalised mesh keys from other tools.
const jsonDecode = src.slice(src.indexOf('local function modelDataFromContents'), src.indexOf('local function importModelFileImpl'));
check('JSON decode maps MeshId', /mesh\.meshId == nil then mesh\.meshId = mesh\.MeshId/.test(jsonDecode), null);
check('JSON decode maps MeshType', /mesh\.meshType == nil then mesh\.meshType = mesh\.MeshType/.test(jsonDecode), null);

console.log(failures === 0 ? '\nPASS' : `\n${failures} FAILED`);
process.exit(failures === 0 ? 0 : 1);
