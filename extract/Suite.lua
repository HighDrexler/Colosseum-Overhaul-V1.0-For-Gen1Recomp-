-- A third name means: only wanted by the job that ends there.
local S={}
local ORDER={
{"GXTexture","extract/GXTexture.lua"},
{"GameCubeDisc","extract/GameCubeDisc.lua"},
{"FSYS","extract/FSYS.lua"},
{"HSD","extract/HSD.lua"},
{"PosePack","extract/PosePack.lua"},
{"StageLights","extract/StageLights.lua"},
{"StageLayers","extract/StageLayers.lua","StageLayers"},
{"PortableMusyX","extract/PortableMusyX.lua","CrowdAmbience"},
{"PortableMusyX","extract/PortableMusyX.lua","WazaSfxBuilder"},
{"CrowdAmbience","extract/CrowdAmbience.lua","CrowdAmbience"},
{"PayloadPreserver","extract/PayloadPreserver.lua"},
{"PackageRGBA","lib/PackageRGBA.lua"},
{"ColosseumDex","lib/ColosseumDex.lua"},
{"ShinySupport","lib/ShinySupport.lua"},
{"PKXMetadata","extract/PKXMetadata.lua"},
{"PokemonMaterial","lib/PokemonMaterial.lua"},
{"PokemonExtractor","extract/PokemonExtractor.lua"},
{"TrainerThrowSource","extract/TrainerThrowSource.lua"},
{"TrainerExtractor","extract/TrainerExtractor.lua"},
{"WazaSequenceExtractor","extract/WazaSequenceExtractor.lua"},
{"ColosseumSpeciesIndex","lib/ColosseumSpeciesIndex.lua"},
{"MoveFXExtractor","extract/MoveFXExtractor.lua"},
{"WazaSfxBuilder","extract/WazaSfxBuilder.lua","WazaSfxBuilder"},
{"ArenaAudienceProfile","lib/ArenaAudienceProfile.lua"},
{"ArenaCacheIdentity","lib/ArenaCacheIdentity.lua"},
{"Sky","lib/Sky.lua"},
{"ArenaBuilder","extract/ArenaBuilder.lua"},
}
function S.load(package,into,last)
into=into or {}
for _,row in ipairs(ORDER) do
if into[row[1]]==nil and (not row[3] or row[3]==last) then into[row[1]]=package(row[2],into) end
if row[1]==last then break end
end
return into
end
function S.sources(read,last)
local out={}
for _,row in ipairs(ORDER) do
if not row[3] or row[3]==last then out[row[2]]=assert(read(row[2]),"missing "..row[2]) end
if row[1]==last then break end
end
return out
end
return S
