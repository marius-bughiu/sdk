# Windows SDK integration candidate

The Windows PR workflow builds the 8.0.134-forever.116 toolset from the PR head with the original-ID NuGet 6.8.2-forever.116 packages. The checked-in `windows-candidate.json` pins the NuGet repository, run, artifact, Actions archive digest and checkout commit. The workflow verifies the package receipt and adds its extracted nupkgs to an ephemeral local feed before the repository’s restore, build and pack steps. The setting `ForeverNuGetVersion` selects those versions for this build.

The job checks both SDK version files, matches the SHA-256 of the toolset’s NuGet configuration, protocol, command, credential and restore task assemblies with the input nupkgs, and checks the dependency manifests. It uploads `windows-sdk-toolset-<attempt>` as a seven-day Actions artifact containing the ZIP and its source receipt. The installer repository checks the SDK in an assembled, installed layout.
