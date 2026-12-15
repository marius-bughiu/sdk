# SDK toolset builds

The servicing branch’s **Build fork artifacts** workflow produces verified Linux and Windows x64 toolsets using the pinned source-built NuGet input. For details on the input receipt, shipping package identities and outputs, see the [candidate build guide](windows-candidate.md).

## Local Linux x64 build

Run `bash .github/fork-release/build.sh` from a fresh checkout on x64 Linux, with Bash, Git, curl, unzip and the build prerequisites for the SDK in `global.json`. Set `RELEASE_STAGE` to an existing, empty, absolute directory outside the checkout and `FOREVER_NUGET_INPUT` to the verified original-ID NuGet package directory containing its `receipt.json`. Arcade restores the pinned tooling and package dependencies through the configured feeds. The release script runs the [upstream Linux build and pack steps](../../eng/build.yml).

The installer consumes `files/dotnet-toolset-internal-<version>.zip` when assembling the standalone SDK. This ZIP contains the SDK toolset and needs the host, runtimes and other components supplied by the installer. The `packages/` directory contains the shipping packages Microsoft.NET.Build.Containers, Microsoft.DotNet.ApiCompat.Tool and Microsoft.DotNet.ApiCompat.Task. Their NuGet identities come from the project sources. Public NuGet publishing under those IDs requires ownership or a separately versioned and named fork package.

`eng/Versions.props` defines the SDK version, initially 8.0.134. The checkout builds the SDK with the NuGet libraries and other dependencies specified in the checkout. Integrate and pin any updated dependencies before describing a release as containing their fixes. An installable Linux SDK assembled from source is built by the dotnet VMR.
