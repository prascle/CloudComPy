#!/bin/bash

# Unified docker Linux64 build script (CloudComPy Conda binaries, non-PyPI),
# to be run INSIDE the docker container (/root, /opt/conda).
# It replaces genCloudComPy_Conda31x_docker.sh (milestone J2d).
#
# Usage: ./genCloudComPy_Conda_docker.sh PYMINOR
#   PYMINOR : 11 | 12 | 13 | 14 | 15     Python minor version (mandatory)
#
# The conda environment is always built from building/CloudComPy3xxQt6_Ubuntu.yml
# (created if missing, reused otherwise).

if [ $# -lt 1 ]; then
  echo "Usage: $0 PYMINOR(11..15)"
  exit 1
fi
export PYMINVER="$1"                                                                            # Python minor version
case ${PYMINVER} in
  11|12|13|14|15) ;;
  *) echo "Error: PYMINOR must be one of 11 12 13 14 15" ; exit 1 ;;
esac

export CLOUDCOMPY_SRC=/root/CloudComPy                                             # CloudComPy source directory
export CLOUDCOMPY_BUILD=/root/buildConda3${PYMINVER}                               # CloudComPy build directory
export CLOUDCOMPY_INSTDIR=/opt/installConda                                        # directory for CloudComPy installs
export CLOUDCOMPY_INSTNAME=CloudComPy3${PYMINVER}                                  # CloudComPy install directory name
export CLOUDCOMPY_INSTALL=${CLOUDCOMPY_INSTDIR}/${CLOUDCOMPY_INSTNAME}             # CloudComPy install directory
export CLOUDCOMPY_TARFILE=CloudComPy_Conda3${PYMINVER}_Linux64_"$(date +"%Y%m%d-%H%M")".tgz # CloudComPy Binary tarfile (will be in ${CLOUDCOMPY_INSTDIR}
export CONDA_ROOT=/opt/conda                                                       # root directory of conda installation
export CONDA_ENV=CloudComPy3${PYMINVER}                                           # conda environment name
export CONDA_PATH=${CONDA_ROOT}/envs/${CONDA_ENV}                                  # conda environment directory
export FBXSDK_REP=/root/fbxsdk                                                     # directory of fbx sdk (remove the plugin Fbx in cmake options if not needed)
export CORK_REP=/root/cork                                                         # directory of cork (remove the plugin Cork in cmake options if not needed)
export LIBIGL_REP=/root/libigl                                                     # directory of libigl (remove the plugin Mesh_Boolean in cmake options if not needed)
export OPENCASCADE_REP=/root/occt                                                  # directory of OpenCascade (remove the plugin Step in cmake options if not needed)
export NBTHREADS="$(grep -c processor /proc/cpuinfo)"                              # number of threads for parallel make

. ${CONDA_ROOT}/etc/profile.d/conda.sh                                             # required to have access to conda commands in a shell script

error_exit()
{
  echo "*** Error $1"
  exit 1
}

# --- conda environment

conda_buildenv()
{
    echo "# --- build conda environment ---"
    conda install -y -n base mamba -c conda-forge
    conda activate ${CONDA_ENV}
    ret=$?
    if [ $ret != "0" ]; then
        conda activate && \
        mamba env create -y -n ${CONDA_ENV} -f ${CLOUDCOMPY_SRC}/building/CloudComPy3${PYMINVER}Qt6_Ubuntu.yml && \
        conda activate ${CONDA_ENV} || error_exit "conda environment ${CONDA_ENV} cannot be built"
    fi
}

# --- CloudComPy build

cloudcompy_setenv()
{
    echo "# --- set CloudComPy build environment ---"
    conda activate ${CONDA_ENV} || error_exit "${CONDA_ENV} is not a conda environment"
    echo ${CLOUDCOMPY_BUILD}
    echo ${CLOUDCOMPY_INSTALL}
    rm -rf ${CLOUDCOMPY_BUILD}
    rm -rf ${CLOUDCOMPY_INSTALL}
    mkdir -p ${CLOUDCOMPY_BUILD} && cd ${CLOUDCOMPY_BUILD} || error_exit "access problem to ${CLOUDCOMPY_BUILD}"
}

cloudcompy_configure()
{
    echo "# --- configure CloudComPy ---"
    cmake --preset legacy-linux \
    -DCMAKE_PREFIX_PATH:PATH="${CONDA_PATH}" \
    -S"${CLOUDCOMPY_SRC}" \
    -B"${CLOUDCOMPY_BUILD}" \
    -G"Unix Makefiles" \
    -DCMAKE_CXX_COMPILER:FILEPATH=/usr/bin/c++ \
    -DCMAKE_C_COMPILER:FILEPATH=/usr/bin/cc \
    -DCMAKE_Fortran_COMPILER:FILEPATH=/usr/bin/gfortran \
    -DCMAKE_INSTALL_PREFIX:PATH="${CLOUDCOMPY_INSTALL}" \
    -DCORK_INCLUDE_DIR:PATH="${CORK_REP}/src" \
    -DCORK_RELEASE_LIBRARY_FILE:FILEPATH="${CORK_REP}/lib/libcork.a" \
    -DDRACO_LIBRARIES:PATH="${CONDA_PATH}/lib/libdraco.a" \
    -DEIGEN_ROOT_DIR:PATH="${CONDA_PATH}/include/eigen3" \
    -DFBX_SDK_INCLUDE_DIR:PATH="${FBXSDK_REP}/include" \
    -DFBX_SDK_LIBRARY_FILE:FILEPATH="${FBXSDK_REP}/lib/gcc/x64/release/libfbxsdk.a" \
    -DGDAL_INCLUDE_DIR:PATH="${CONDA_PATH}/include" \
    -DGDAL_LIBRARY:FILEPATH="${CONDA_PATH}/lib/libgdal.so" \
    -DGMP_INCLUDE_DIR:PATH="${CONDA_PATH}/include" \
    -DGMP_LIBRARIES:FILEPATH="${CONDA_PATH}/lib/libgmp.so" \
    -DLIBIGL_INCLUDE_DIR:PATH="${LIBIGL_REP}/libigl/include" \
    -DLIBIGL_RELEASE_LIBRARY_FILE:FILEPATH="${LIBIGL_REP}/install/lib/libigl.a" \
    -DMPFR_INCLUDE_DIR:PATH="${CONDA_PATH}/include" \
    -DMPFR_LIBRARIES:FILEPATH="${CONDA_PATH}/lib/libmpfr.so" \
    -DMPIR_INCLUDE_DIR:PATH="${CONDA_PATH}/include" \
    -DMPIR_RELEASE_LIBRARY_FILE:FILEPATH="${CONDA_PATH}/lib/libgmp.so" \
    -DOPENCASCADE_INC_DIR:PATH="${OPENCASCADE_REP}/include/opencascade" \
    -DOPENCASCADE_LIB_DIR:PATH="${OPENCASCADE_REP}/lib" \
    -DPLUGIN_IO_QFBX:BOOL="0" \
    -DPLUGIN_IO_QSTEP:BOOL="0" \
    -DPLUGIN_STANDARD_QCORK:BOOL="0" \
    -DPLUGIN_STANDARD_QMESH_BOOLEAN:BOOL="0" \
    -DPYTHON_PREFERED_VERSION:STRING="3.${PYMINVER}" \
    -DXercesC_INCLUDE_DIR:PATH="${CONDA_PATH}/include" \
    -DXercesC_LIBRARY_DEBUG:FILEPATH="XercesC_LIBRARY_DEBUG-NOTFOUND" \
    -DXercesC_LIBRARY_RELEASE:FILEPATH="${CONDA_PATH}/lib/libxerces-c.so" \
    -DZLIB_INCLUDE_DIR:PATH="${CONDA_PATH}/include" \
    -DZLIB_LIBRARY_RELEASE:FILEPATH="${CONDA_PATH}/lib/libz.so"
}

cloudcompy_build()
{
    echo "# --- build and install CloudComPy ---"
    cd ${CLOUDCOMPY_BUILD} && make -j${NBTHREADS} && make install
}

cloudcompy_tarfile()
{
    echo "# --- generate CloudComPy binaries tarfile ---"
    cd ${CLOUDCOMPY_INSTDIR} && rm -f ${CLOUDCOMPY_TARFILE} &&\
    tar cvzf ${CLOUDCOMPY_TARFILE} ${CLOUDCOMPY_INSTNAME}
}

cloudcompy_test()
{
    echo "# --- test CloudComPy ---"
    cd ${CLOUDCOMPY_INSTALL} && \
    . cloudComPy/envCloudComPy.sh activate && \
    export QT_QPA_PLATFORM=offscreen && \
    rm -rf ~/CloudComPy/Data && \
    cd cloudComPy/doc/PythonAPI_test && ctest
}

conda_buildenv && \
cloudcompy_setenv && \
cloudcompy_configure && \
cloudcompy_build && \
cloudcompy_tarfile && \
cloudcompy_test
