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

message( STATUS "post install process ...")
if (WIN32)
    message( STATUS "generate bundle and documentation (a few minutes, silent mode)...")
    execute_process( COMMAND postInstall/genBundle.bat )
    execute_process( COMMAND postInstall/genSphinxDoc.bat )
elseif( APPLE )
    execute_process( COMMAND pwd )
    message( STATUS "add libraries to bundle ...")
    execute_process( COMMAND python ${CMAKE_SOURCE_DIR}/CloudCompare/scripts/mac/bundle/libBundleCloudCompare.py ${CMAKE_INSTALL_PREFIX})
    message( STATUS "signature ...")
    # --- developper signature (CC_BUNDLE_SIGN) is set in .zshrc 
    execute_process( COMMAND python ${CMAKE_SOURCE_DIR}/CloudCompare/scripts/mac/bundle/signatureCloudCompare.py ${CMAKE_INSTALL_PREFIX})
    message( STATUS "generate documentation ...")
    execute_process( COMMAND chmod +x postInstall/genSphinxDoc.zsh )
    execute_process( COMMAND zsh postInstall/genSphinxDoc.zsh ERROR_QUIET )
else()
    execute_process( COMMAND pwd )
    message( STATUS "generate bundle and documentation ...")
    execute_process( COMMAND chmod +x postInstall/genLinuxBundle.sh )
    execute_process( COMMAND postInstall/genLinuxBundle.sh )
    execute_process( COMMAND bash postInstall/genSphinxDoc.sh )
endif()
message( STATUS "... Done")

