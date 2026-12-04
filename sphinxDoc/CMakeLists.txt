##########################################################################
#                                                                        #
#                              CloudComPy                                #
#                                                                        #
#  This program is free software; you can redistribute it and/or modify  #
#  it under the terms of the GNU General Public License as published by  #
#  the Free Software Foundation; either version 3 of the License, or     #
#  any later version.                                                    #
#                                                                        #
#  This program is distributed in the hope that it will be useful,       #
#  but WITHOUT ANY WARRANTY; without even the implied warranty of        #
#  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the          #
#  GNU General Public License for more details.                          #
#                                                                        #
#  You should have received a copy of the GNU General Public License     #
#  along with this program. If not, see <https://www.gnu.org/licenses/>. #
#                                                                        #
#          Copyright 2020-2025 Paul RASCLE www.openfields.fr             #
#                                                                        #
##########################################################################

message(STATUS "cloudComPy Sphinx doc generation")

# --- Sphinx Documentation

set(RSTFILES
    Canupo.rst
    ccFacet.rst
    ccMesh.rst
    ccOctree.rst
    ccPointCloud.rst
    ccPolyline.rst
    ccPrimitives.rst
    ccSensor.rst
    cloudComPy.rst
    cloudSamplingTools.rst
    colors.rst
    CSF.rst
    DistanceComputationTools.rst
    GeometricalAnalysisTools.rst
    HoughNormals.rst
    HPR.rst
    index.rst
    introduction.rst
    license.rst
    M3C2.rst
    MeshBoolean.rst
    MinimalBoundingBox.rst
    Neighbourhood.rst
    PCL.rst
    PCV.rst
    PoissonRecon.rst
    RANSAC_SD.rst
    ScalarField.rst
    SRA.rst
    tables.rst
    userEntities.rst
    userIntro.rst
    userLoad.rst
    userNumpy.rst
    userSave.rst
    userUseCases.rst
    version.rst
    )

if( BUILD_PYPI )
    set(IS_PYPI_BUILD "true")
    # REPO_DIR is consumed ONLY here, as REPO_GIT_DIR: it gives the reference
    # doc the git version string when the build tree differs from the source
    # tree (wheel builds driven from an install/prefix tree). The wheel
    # families must keep it set (audit J2a, section 5.7).
    # J3c3: plain BUILD_PYPI builds (tar deliverable, same tree as the wheel:
    # genCloudComPy_Conda_Ubuntu.sh, or a bare "cmake --preset wheel-linux"
    # without the environment) do not define REPO_DIR: fall back to the
    # source directory, as in the non-PyPI branch.
    if(NOT REPO_DIR)
        set(REPO_DIR "${CMAKE_SOURCE_DIR}")
    endif()
    set(REPO_GIT_DIR "${REPO_DIR}")
else()
    set(IS_PYPI_BUILD "false")
    set(REPO_GIT_DIR "${CMAKE_SOURCE_DIR}")
endif()
message(STATUS "REPO_GIT_DIR: ${REPO_GIT_DIR}")

set(SPHINXOPTS )
set(SOURCEDIR ${CMAKE_CURRENT_SOURCE_DIR})
set(SPHINXDOCTREES "${CMAKE_CURRENT_BINARY_DIR}/doctrees")
set(ALLSPHINXOPTS "${SPHINXOPTS} ${SOURCEDIR}")
set(SPHINXBUILD sphinx-build)

string(TIMESTAMP BUILD_DATE "%Y/%m/%d")

execute_process(
    COMMAND git rev-parse --short HEAD
    WORKING_DIRECTORY ${REPO_GIT_DIR}
    OUTPUT_VARIABLE CLOUDCOMPY_GIT_COMMIT
    OUTPUT_STRIP_TRAILING_WHITESPACE
)
message(STATUS "CLOUDCOMPY_GIT_COMMIT: ${CLOUDCOMPY_GIT_COMMIT}")

execute_process(
    COMMAND git rev-parse --short HEAD
    WORKING_DIRECTORY ${REPO_GIT_DIR}/CloudCompare
    OUTPUT_VARIABLE CLOUDCOMPARE_GIT_COMMIT
    OUTPUT_STRIP_TRAILING_WHITESPACE
)
message(STATUS "CLOUDCOMPARE_GIT_COMMIT: ${CLOUDCOMPARE_GIT_COMMIT}")

execute_process(
    COMMAND git log -1 --format=%cd --date=format:%Y/%m/%d
    WORKING_DIRECTORY ${REPO_GIT_DIR}
    OUTPUT_VARIABLE CLOUDCOMPY_COMMIT_DATE
    OUTPUT_STRIP_TRAILING_WHITESPACE
)
message(STATUS "CLOUDCOMPY_COMMIT_DATE: ${CLOUDCOMPY_COMMIT_DATE}")

execute_process(
    COMMAND git log -1 --format=%cd --date=format:%Y/%m/%d
    WORKING_DIRECTORY ${REPO_GIT_DIR}/CloudCompare
    OUTPUT_VARIABLE CLOUDCOMPARE_COMMIT_DATE
    OUTPUT_STRIP_TRAILING_WHITESPACE
)
message(STATUS "CLOUDCOMPARE_COMMIT_DATE: ${CLOUDCOMPARE_COMMIT_DATE}")

configure_file(conf.py.in conf.py @ONLY)
configure_file(getDependency.py.in getDependency.py)

if(WIN32)
    if (INSTALL_PREREQUISITE_LIBRARIES)
        configure_file(genSphinxDocWindowsDeployQt.bat.in genSphinxDoc.bat @ONLY)
        configure_file(genBundleDeployQt.bat.in genBundle.bat @ONLY)
    else()
        configure_file(genSphinxDocWindows.bat.in genSphinxDoc.bat @ONLY)
        configure_file(genBundle.bat.in genBundle.bat @ONLY)
        configure_file(WinBundle.py.in.py WinBundle.py @ONLY)
    endif()
elseif (USE_CONDA_PACKAGES)
    if(APPLE)
	    configure_file(genSphinxDocMacOSConda.zsh.in genSphinxDoc.zsh @ONLY )
	    #configure_file(libBundleCloudComPy.py.in libBundleCloudComPy.py)
	    #configure_file(signatureCloudComPy.sh.in signatureCloudComPy.sh @ONLY )
    else()
	    configure_file(genSphinxDocConda.sh.in genSphinxDoc.sh @ONLY)
        configure_file(getDependency.py.in getDependency.py @ONLY)
        configure_file(genLinuxBundle.sh.in genLinuxBundle.sh)
    endif()
else()
    message( STATUS "Sphinx doc will be generated without conda dependencies (native build)" )
    configure_file(genSphinxDoc.sh.in genSphinxDoc.sh @ONLY)
    configure_file(getDependency.py.in getDependency.py @ONLY)
    configure_file(genLinuxBundle_native.sh.in genLinuxBundle.sh @ONLY)
endif()

add_custom_target(BUILD_HTML ALL
    COMMAND ${CMAKE_COMMAND} -E make_directory doctrees
    DEPENDS ${RSTFILES} _cloudComPy
    WORKING_DIRECTORY ${CMAKE_CURRENT_BINARY_DIR}
)

option( BUILD_REFERENCE_DOC "Build reference documentation for CloudComPy" ON )

# --- Post-install: bundle (packaging) and reference documentation
# J3c3: the post-install script does two independent things, now gated by
# independent options: the bundle of prerequisite libraries is part of the
# PyPI packaging and follows BUILD_PYPI; the reference documentation follows
# BUILD_REFERENCE_DOC. Historically both were gated by BUILD_REFERENCE_DOC:
# with the option off (lean CI presets), the PyPI packages were built without
# the bundle, which was the root cause of the Windows import hang (the Qt
# platform plugins were missing from the package). The single entry point
# postInstallPyPI.cmake is kept on purpose (project decision: manage the
# post-install scripts from one place).

if ( BUILD_PYPI )
    message( STATUS "post-install bundle will be generated at install" )
    install(CODE "set(CMAKE_SOURCE_DIR \"${CMAKE_SOURCE_DIR}\")")
    install(CODE "set(CMAKE_INSTALL_PREFIX \"${CMAKE_INSTALL_PREFIX}\")")
    install(CODE "set(WHEEL_TAG \"${WHEEL_TAG}\")")
    # J3c3: capture the configured sphinxDoc binary directory; it is valid
    # for the scikit wheel builds AND the plain BUILD_PYPI builds (same
    # layout), postInstallPyPI.cmake no longer rebuilds the path.
    install(CODE "set(SPHINXDOC_BINARY_DIR \"${CMAKE_CURRENT_BINARY_DIR}\")")
    # J3c3: the documentation part of the post-install stays gated by
    # BUILD_REFERENCE_DOC, transmitted to the install script.
    install(CODE "set(BUILD_REFERENCE_DOC \"${BUILD_REFERENCE_DOC}\")")
    install( SCRIPT postInstallPyPI.cmake )
elseif ( BUILD_REFERENCE_DOC )
    message( STATUS "Sphinx documentation will be generated at install" )
    install(CODE "set(CMAKE_SOURCE_DIR \"${CMAKE_SOURCE_DIR}\")")
    install(CODE "set(CMAKE_INSTALL_PREFIX \"${CMAKE_INSTALL_PREFIX}\")")
    install( SCRIPT postInstall.cmake )
endif()


